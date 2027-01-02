//! Unmetered, call-local wire primitives. No publication or error arbitration.
use crate::{ErrorBit, OctetCount};
use std::marker::PhantomData;

pub use crate::BitOffset as BitPos;
pub type Octet = u8;

mod scalar;
pub use scalar::{BitOrder, ByteOrder, Scalar, WriteMap};

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum Fault {
    ArithmeticOverflow,
    InvalidDescriptorCoordinate,
    InvalidRegion,
    InvalidCursor,
    StaleFrame,
    OutOfRegion,
    TruncatedInput,
    TrailingInput,
    OutputTooSmall,
    InvalidFieldWidth,
    UnsupportedWidth,
    InvalidOrder,
    ValueOutOfRange,
    OverlappingOwnership,
    InvalidMap,
}

/// Local primitive failure, with a frozen absolute position when one exists.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct WireError {
    pub fault: Fault,
    pub bit: ErrorBit,
}

impl Fault {
    fn at(self, pos: BitPos) -> WireError {
        WireError {
            fault: self,
            bit: Some(pos),
        }
    }

    fn unlocated(self) -> WireError {
        WireError {
            fault: self,
            bit: None,
        }
    }
}

type Result<T> = std::result::Result<T, WireError>;

pub fn bit_count(octets: OctetCount) -> Result<u64> {
    octets
        .0
        .checked_mul(8)
        .ok_or(Fault::ArithmeticOverflow.unlocated())
}

/// Normalize one-based LSB numbering before entering a live frame.
pub fn schema_offset(octet: u64, bit_number_lsb: u8) -> Result<u64> {
    if !(1..=8).contains(&bit_number_lsb) {
        return Err(Fault::InvalidDescriptorCoordinate.unlocated());
    }
    let index = octet
        .checked_sub(1)
        .ok_or(Fault::InvalidDescriptorCoordinate.unlocated())?;
    bit_count(OctetCount(index))?
        .checked_add(u64::from(8 - bit_number_lsb))
        .ok_or(Fault::ArithmeticOverflow.unlocated())
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Region {
    start: BitPos,
    end: BitPos,
}

impl Region {
    pub fn new(start: BitPos, end: BitPos) -> Result<Self> {
        if start.0 > end.0 {
            return Err(Fault::InvalidRegion.at(start));
        }
        Ok(Self { start, end })
    }

    pub fn start(self) -> BitPos {
        self.start
    }

    pub fn end(self) -> BitPos {
        self.end
    }

    fn contains_boundary(self, pos: BitPos) -> bool {
        self.start.0 <= pos.0 && pos.0 <= self.end.0
    }

    fn check_child(self, inner: Self) -> Result<()> {
        if inner.start.0 < self.start.0 {
            return Err(Fault::OutOfRegion.at(inner.start));
        }
        if inner.end.0 > self.end.0 {
            return Err(Fault::OutOfRegion.at(self.end));
        }
        Ok(())
    }
}

// Invariant lifetime isolates different roots even when their serials match.
type Brand<'root> = PhantomData<fn(&'root ()) -> &'root ()>;

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
struct Instance<'root> {
    serial: u64,
    brand: Brand<'root>,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Coord<'root> {
    owner: Instance<'root>,
    offset: u64,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Cursor<'root> {
    owner: Instance<'root>,
    bound: u64,
    pos: BitPos,
}

impl Cursor<'_> {
    pub fn pos(self) -> BitPos {
        self.pos
    }
}

/// A root brand cannot escape this callback. Child handles can be retained
/// within the root but cannot be used after their occurrence returns.
pub fn with_root<T>(region: Region, run: impl for<'r> FnOnce(&mut Frame<'r>) -> T) -> T {
    run(&mut Frame {
        owner: Instance {
            serial: 0,
            brand: PhantomData,
        },
        bound: 0,
        last_serial: 0,
        origin: region.start,
        region,
    })
}

pub struct Frame<'root> {
    owner: Instance<'root>,
    bound: u64,
    last_serial: u64,
    origin: BitPos,
    region: Region,
}

impl<'r> Frame<'r> {
    pub fn region(&self) -> Region {
        self.region
    }

    /// Enter a new message occurrence. Never recycle a serial, including
    /// on failure. The parent's origin and bounds are restored on both exits.
    pub fn child<T>(
        &mut self,
        region: Region,
        run: impl FnOnce(&mut Self) -> Result<T>,
    ) -> Result<T> {
        self.enter(region, true, run)?
    }

    /// Narrow a bound without rebasing the message's coordinates.
    pub fn bounded<T>(
        &mut self,
        region: Region,
        run: impl FnOnce(&mut Self) -> Result<T>,
    ) -> Result<T> {
        self.enter(region, false, run)?
    }

    /// Enter a child occurrence whose closure carries a caller-defined error.
    /// The frame identity, origin, bound and region are restored on both
    /// exits; only frame entry/validation failures are wire errors.
    pub fn child_scope<T>(
        &mut self,
        region: Region,
        run: impl FnOnce(&mut Self) -> T,
    ) -> Result<T> {
        self.enter(region, true, run)
    }

    fn enter<T>(
        &mut self,
        region: Region,
        rebase: bool,
        run: impl FnOnce(&mut Self) -> T,
    ) -> Result<T> {
        self.region.check_child(region)?;
        let serial = self
            .last_serial
            .checked_add(1)
            .ok_or(Fault::ArithmeticOverflow.at(region.start))?;
        let parent = (self.owner, self.origin, self.region, self.bound);
        self.last_serial = serial;
        self.bound = serial;
        if rebase {
            self.owner.serial = serial;
            self.origin = region.start;
        }
        self.region = region;
        let result = run(self);
        (self.owner, self.origin, self.region, self.bound) = parent;
        Ok(result)
    }

    pub fn relative(&self, offset: u64) -> Coord<'r> {
        Coord {
            owner: self.owner,
            offset,
        }
    }

    pub fn from_abs(&self, pos: BitPos) -> Result<Coord<'r>> {
        if !self.region.contains_boundary(pos) {
            return Err(Fault::OutOfRegion.at(pos));
        }
        let offset = pos
            .0
            .checked_sub(self.origin.0)
            .ok_or(Fault::ArithmeticOverflow.at(pos))?;
        Ok(self.relative(offset))
    }

    fn absolute_start(&self, coord: Coord<'r>) -> Result<BitPos> {
        if coord.owner != self.owner {
            return Err(Fault::StaleFrame.unlocated());
        }
        self.origin
            .0
            .checked_add(coord.offset)
            .map(BitPos)
            .ok_or(Fault::ArithmeticOverflow.at(self.origin))
    }

    /// Width zero asks for a boundary only. It grants no bit access.
    pub fn to_abs(&self, coord: Coord<'r>, width: u64) -> Result<BitPos> {
        let start = self.absolute_start(coord)?;
        let end = checked_end(start, width)?;
        self.region.check_child(Region { start, end })?;
        Ok(start)
    }

    pub fn cursor(&self, pos: BitPos) -> Result<Cursor<'r>> {
        if !self.region.contains_boundary(pos) {
            return Err(Fault::InvalidCursor.at(pos));
        }
        Ok(Cursor {
            owner: self.owner,
            bound: self.bound,
            pos,
        })
    }

    pub fn check_cursor(&self, cursor: Cursor<'r>) -> Result<()> {
        if cursor.owner != self.owner || cursor.bound != self.bound {
            return Err(Fault::StaleFrame.unlocated());
        }
        Ok(())
    }

    /// Offset of an absolute position relative to this message origin. The
    /// position must lie within the current frame region.
    pub fn relative_position(&self, pos: BitPos) -> Result<u64> {
        if !self.region.contains_boundary(pos) {
            return Err(Fault::OutOfRegion.at(pos));
        }
        pos.0
            .checked_sub(self.origin.0)
            .ok_or(Fault::ArithmeticOverflow.at(pos))
    }

    pub fn exact(&self, cursor: Cursor<'r>) -> Result<()> {
        self.check_cursor(cursor)?;
        if cursor.pos != self.region.end {
            return Err(Fault::TrailingInput.at(cursor.pos));
        }
        Ok(())
    }
}

fn checked_end(start: BitPos, width: u64) -> Result<BitPos> {
    start
        .0
        .checked_add(width)
        .map(BitPos)
        .ok_or(Fault::ArithmeticOverflow.at(start))
}
