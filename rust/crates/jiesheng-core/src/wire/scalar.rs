use super::{
    BitPos, Coord, Cursor, Fault, Frame, Octet, OctetCount, Region, Result, bit_count, checked_end,
};

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum ByteOrder {
    Big,
    Little,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum BitOrder {
    MsbFirst,
    LsbFirst,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Scalar {
    pub width: u64,
    pub bytes: ByteOrder,
    pub bits: BitOrder,
}

impl Scalar {
    pub fn unsigned(width: u64) -> Self {
        Self {
            width,
            bytes: ByteOrder::Big,
            bits: BitOrder::MsbFirst,
        }
    }

    fn validate(self, start: BitPos) -> Result<()> {
        match self.width {
            0 => Err(Fault::InvalidFieldWidth.at(start)),
            65.. => Err(Fault::UnsupportedWidth.at(start)),
            w if self.bytes == ByteOrder::Little && !w.is_multiple_of(8) => {
                Err(Fault::InvalidOrder.at(start))
            }
            _ => Ok(()),
        }
    }

    // Field-relative chunks, independent of physical octet alignment.
    // Called only for i < width <= 64. Both terms sum to at most width - 1.
    fn significance(self, i: u64) -> u64 {
        let chunk = i - i % 8;
        let size = (self.width - chunk).min(8);
        let base = match self.bytes {
            ByteOrder::Big => self.width - chunk - size,
            ByteOrder::Little => chunk,
        };
        let within = match self.bits {
            BitOrder::MsbFirst => size - 1 - i % 8,
            BitOrder::LsbFirst => i % 8,
        };
        base + within
    }
}

fn capacity(len: usize) -> Result<BitPos> {
    let count = u64::try_from(len).map_err(|_| Fault::ArithmeticOverflow.unlocated())?;
    bit_count(OctetCount(count)).map(BitPos)
}

fn index(pos: BitPos) -> Result<usize> {
    usize::try_from(pos.0 / 8).map_err(|_| Fault::ArithmeticOverflow.at(pos))
}

fn mask(pos: BitPos) -> Octet {
    0x80 >> (pos.0 % 8)
}

fn contained(
    region: Region,
    start: BitPos,
    end: BitPos,
    physical: BitPos,
    short: Fault,
) -> Result<()> {
    if start.0 < region.start.0 {
        return Err(Fault::OutOfRegion.at(start));
    }
    // The entire active region must fit, even if this field alone fits.
    // At equal bounds a crossing is a physical failure.
    if region.end.0 > physical.0 || (region.end == physical && end.0 > physical.0) {
        return Err(short.at(physical));
    }
    if end.0 > region.end.0 {
        return Err(Fault::OutOfRegion.at(region.end));
    }
    Ok(())
}

impl<'r> Frame<'r> {
    /// Validate a scalar read without reading bits. Metered callers use this
    /// to precharge against the exact span before touching the input.
    pub fn preflight_read(
        &self,
        input: &[Octet],
        cursor: Cursor<'r>,
        scalar: Scalar,
    ) -> Result<(BitPos, Cursor<'r>)> {
        self.check_cursor(cursor)?;
        let start = cursor.pos;
        scalar.validate(start)?;
        let end = checked_end(start, scalar.width)?;
        let physical = capacity(input.len())?;
        contained(self.region, start, end, physical, Fault::TruncatedInput)?;
        Ok((start, Cursor { pos: end, ..cursor }))
    }

    /// Validate an arbitrary-width cursor span without reading bits.
    pub fn preflight_bits(
        &self,
        input: &[Octet],
        cursor: Cursor<'r>,
        width: u64,
    ) -> Result<(BitPos, Cursor<'r>)> {
        self.check_cursor(cursor)?;
        let start = cursor.pos;
        let end = checked_end(start, width)?;
        let physical = capacity(input.len())?;
        contained(self.region, start, end, physical, Fault::TruncatedInput)?;
        Ok((start, Cursor { pos: end, ..cursor }))
    }

    /// The caller retains the old cursor on rejection. No speculative indexing.
    pub fn read(
        &self,
        input: &[Octet],
        cursor: Cursor<'r>,
        scalar: Scalar,
    ) -> Result<(u64, Cursor<'r>)> {
        let (start, next) = self.preflight_read(input, cursor, scalar)?;
        let physical = capacity(input.len())?;
        let end = next.pos;
        let mut value = 0;
        for p in start.0..end.0 {
            let pos = BitPos(p);
            let byte = input
                .get(index(pos)?)
                .ok_or(Fault::TruncatedInput.at(physical))?;
            if byte & mask(pos) != 0 {
                value |= 1u64 << scalar.significance(p - start.0);
            }
        }
        Ok((value, next))
    }

    /// Validate a scalar write against an explicit physical bit bound without
    /// claiming ownership. Metered callers pass their configured output bound
    /// here and check their private staging separately after reservation.
    pub fn preflight_write(
        &self,
        coord: Coord<'r>,
        scalar: Scalar,
        value: u64,
        physical: BitPos,
    ) -> Result<(BitPos, BitPos)> {
        let start = self.absolute_start(coord)?;
        scalar.validate(start)?;
        if scalar.width < 64 && value >= (1u64 << scalar.width) {
            return Err(Fault::ValueOutOfRange.at(start));
        }
        let end = checked_end(start, scalar.width)?;
        contained(self.region, start, end, physical, Fault::OutputTooSmall)?;
        Ok((start, end))
    }

    /// An explicit-position write cannot advance the layout cursor.
    pub fn write(
        &self,
        output: &mut WriteMap<'_>,
        coord: Coord<'r>,
        scalar: Scalar,
        value: u64,
    ) -> Result<()> {
        let physical = capacity(output.image.len())?;
        let (start, end) = self.preflight_write(coord, scalar, value, physical)?;
        output.claim(start, end, scalar, value)
    }
}

/// Caller-owned, private bytes and active physical ownership. Neither slice
/// is published here. Existing marks may belong to earlier fields.
pub struct WriteMap<'a> {
    image: &'a mut [Octet],
    owned: &'a mut [Octet],
}

struct Patch<'a> {
    byte: &'a mut Octet,
    owner: &'a mut Octet,
    next_byte: Octet,
    next_owner: Octet,
}

impl<'a> WriteMap<'a> {
    pub fn new(image: &'a mut [Octet], owned: &'a mut [Octet]) -> Result<Self> {
        if image.len() != owned.len() {
            return Err(Fault::InvalidMap.unlocated());
        }
        Ok(Self { image, owned })
    }

    /// Check that no bit in [start, end) already has a primary owner. Bits
    /// beyond the current staging length are unowned. This never mutates.
    pub fn check_unowned(&self, start: BitPos, end: BitPos) -> Result<()> {
        for p in start.0..end.0 {
            let pos = BitPos(p);
            let Ok(byte) = usize::try_from(pos.0 / 8) else {
                return Ok(());
            };
            let Some(owner) = self.owned.get(byte) else {
                return Ok(());
            };
            if owner & mask(pos) != 0 {
                return Err(Fault::OverlappingOwnership.at(pos));
            }
        }
        Ok(())
    }

    pub fn first_gap(&self, region: Region) -> Result<Option<BitPos>> {
        let physical = capacity(self.owned.len())?;
        if region.end.0 > physical.0 {
            return Err(Fault::OutputTooSmall.at(physical));
        }
        for p in region.start.0..region.end.0 {
            let pos = BitPos(p);
            let byte = self
                .owned
                .get(index(pos)?)
                .ok_or(Fault::InvalidMap.at(pos))?;
            if byte & mask(pos) == 0 {
                return Ok(Some(pos));
            }
        }
        Ok(None)
    }

    /// Write a previously validated span. Metered callers preflight the
    /// coordinate, width, value domain, containment and ownership, reserve
    /// their private staging and charge the transfer before calling this.
    pub fn claim(&mut self, start: BitPos, end: BitPos, scalar: Scalar, value: u64) -> Result<()> {
        // At most nine distinct octets for an unaligned 64-bit word.
        // Acquire disjoint byte references and prepare both replacements
        // before the first store. Never use a mutable RangeFrom slice.
        let first = index(start)?;
        let mut bytes = self.image.iter_mut().skip(first);
        let mut owners = self.owned.iter_mut().skip(first);
        let mut patches = [const { None }; 9];
        let mut p = start.0;
        for slot in &mut patches {
            if p == end.0 {
                break;
            }
            let byte = bytes.next().ok_or(Fault::InvalidMap.at(BitPos(p)))?;
            let owner = owners.next().ok_or(Fault::InvalidMap.at(BitPos(p)))?;
            let mut next_byte = *byte;
            let mut next_owner = *owner;
            loop {
                let bit = mask(BitPos(p));
                if next_owner & bit != 0 {
                    return Err(Fault::OverlappingOwnership.at(BitPos(p)));
                }
                next_owner |= bit;
                if value & (1u64 << scalar.significance(p - start.0)) != 0 {
                    next_byte |= bit;
                } else {
                    next_byte &= !bit;
                }
                // p < checked end, so even an end of u64::MAX is safe.
                p += 1;
                if p == end.0 || p.is_multiple_of(8) {
                    break;
                }
            }
            *slot = Some(Patch {
                byte,
                owner,
                next_byte,
                next_owner,
            });
        }
        if p != end.0 {
            return Err(Fault::InvalidMap.at(BitPos(p)));
        }
        for patch in patches.into_iter().flatten() {
            *patch.byte = patch.next_byte;
            *patch.owner = patch.next_owner;
        }
        Ok(())
    }
}
