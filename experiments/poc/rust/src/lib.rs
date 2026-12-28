use prost_reflect::DescriptorPool;

pub const BIT_FIELDS: [(usize, u32); 12] = [
    (0, 3), (3, 5), (8, 6), (14, 10), (24, 12), (36, 16),
    (52, 24), (76, 32), (108, 7), (115, 9), (124, 11), (135, 13),
];

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct BitRegion {
    pub start: usize,
    pub end: usize,
}

impl BitRegion {
    pub fn new(start: usize, end: usize) -> Result<Self, &'static str> {
        if start > end {
            return Err("invalid region: start exceeds end");
        }
        Ok(Self { start, end })
    }

    fn validate(self, capacity: usize) -> Result<(), &'static str> {
        if self.start > self.end {
            return Err("invalid region: start exceeds end");
        }
        if self.end > capacity {
            return Err("region exceeds wire capacity");
        }
        Ok(())
    }

    fn contains(self, start: usize, end: usize) -> bool {
        self.start <= start && start <= end && end <= self.end
    }
}

fn checked_bit_capacity(byte_len: usize) -> Result<usize, &'static str> {
    byte_len.checked_mul(8).ok_or("wire bit capacity overflow")
}

fn checked_width(width: u32) -> Result<usize, &'static str> {
    if width == 0 {
        return Err("bit width must be at least one");
    }
    if width > 64 {
        return Err("bit width exceeds 64");
    }
    usize::try_from(width).map_err(|_| "bit width conversion overflow")
}

pub fn read_bits(data: &[u8], start: usize, width: u32) -> Result<u64, &'static str> {
    let capacity = checked_bit_capacity(data.len())?;
    let region = BitRegion::new(0, capacity)?;
    read_bits_in_region(data, region, start, width)
}

pub fn read_bits_in_region(
    data: &[u8],
    region: BitRegion,
    start: usize,
    width: u32,
) -> Result<u64, &'static str> {
    let width = checked_width(width)?;
    let capacity = checked_bit_capacity(data.len())?;
    region.validate(capacity)?;
    let end = start.checked_add(width).ok_or("bit offset overflow")?;
    if !region.contains(start, end) {
        return Err("bit field exceeds active region");
    }

    let mut value = 0u64;
    for bit in 0..width {
        let absolute = start + bit;
        let octet = data[absolute / 8];
        let bit_from_msb = absolute % 8;
        if octet & (1 << (7 - bit_from_msb)) != 0 {
            value |= 1u64 << (width - 1 - bit);
        }
    }
    Ok(value)
}

pub fn write_bits(
    data: &mut [u8],
    start: usize,
    width: u32,
    value: u64,
) -> Result<(), &'static str> {
    let capacity = checked_bit_capacity(data.len())?;
    let region = BitRegion::new(0, capacity)?;
    write_bits_in_region(data, region, start, width, value)
}

pub fn write_bits_in_region(
    data: &mut [u8],
    region: BitRegion,
    start: usize,
    width: u32,
    value: u64,
) -> Result<(), &'static str> {
    let width = checked_width(width)?;
    let capacity = checked_bit_capacity(data.len())?;
    region.validate(capacity)?;
    let end = start.checked_add(width).ok_or("bit offset overflow")?;
    if !region.contains(start, end) {
        return Err("bit field exceeds active region");
    }
    if width < 64 && value >= (1u64 << width) {
        return Err("value does not fit bit width");
    }

    // All fallible checks are complete. The loop touches only the validated
    // interval, preserving every neighboring bit.
    for bit in 0..width {
        let absolute = start + bit;
        let mask = 1u8 << (7 - (absolute % 8));
        let source_bit = (value >> (width - 1 - bit)) & 1;
        if source_bit == 1 {
            data[absolute / 8] |= mask;
        } else {
            data[absolute / 8] &= !mask;
        }
    }
    Ok(())
}

pub fn run_bit_workload(iterations: u64) -> Result<u64, &'static str> {
    let mut checksum = 0u64;
    for round in 0..iterations {
        let mut frame = [0u8; 24];
        for (index, (start, width)) in BIT_FIELDS.iter().enumerate() {
            let raw = round
                .wrapping_mul(0x9E37_79B9_7F4A_7C15)
                .rotate_left((index as u32 * 7) % 64)
                ^ (index as u64).wrapping_mul(0xD6E8_FEB8_6659_FD93);
            let mask = if *width == 64 { u64::MAX } else { (1u64 << *width) - 1 };
            write_bits(&mut frame, *start, *width, raw & mask)?;
        }
        for (index, (start, width)) in BIT_FIELDS.iter().enumerate() {
            let value = read_bits(&frame, *start, *width)?;
            checksum = checksum.rotate_left(5) ^ value ^ index as u64;
        }
    }
    Ok(checksum)
}

pub fn load_descriptor_set(bytes: &[u8]) -> Result<DescriptorPool, prost_reflect::DescriptorError> {
    DescriptorPool::decode(bytes)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bit_fields_round_trip_and_preserve_neighbors() {
        let mut bytes = [0xA5u8; 24];
        for (index, (start, width)) in BIT_FIELDS.iter().enumerate() {
            let mask = if *width == 64 { u64::MAX } else { (1u64 << width) - 1 };
            let value = (0x1234_5678_9ABC_DEF0u64.rotate_left(index as u32 * 3)) & mask;
            write_bits(&mut bytes, *start, *width, value).unwrap();
            assert_eq!(read_bits(&bytes, *start, *width).unwrap(), value);
        }
    }

    #[test]
    fn shared_octet_fields_decode_and_encode_as_expected() {
        let input = [0xB2u8];
        assert_eq!(read_bits(&input, 0, 3).unwrap(), 5);
        assert_eq!(read_bits(&input, 3, 5).unwrap(), 18);

        let mut output = [0u8];
        write_bits(&mut output, 0, 3, 5).unwrap();
        write_bits(&mut output, 3, 5, 18).unwrap();
        assert_eq!(output, [0xB2]);

        let mut reverse = [0u8];
        write_bits(&mut reverse, 3, 5, 18).unwrap();
        write_bits(&mut reverse, 0, 3, 5).unwrap();
        assert_eq!(reverse, [0xB2]);
    }

    #[test]
    fn write_preserves_neighboring_bits() {
        let mut output = [0xFFu8];
        write_bits(&mut output, 0, 3, 5).unwrap();
        assert_eq!(output, [0xBF]);
    }

    #[test]
    fn rejects_zero_and_oversized_widths() {
        assert!(read_bits(&[0], 0, 0).is_err());
        assert!(write_bits(&mut [0], 0, 0, 0).is_err());
        assert!(read_bits(&[0; 16], 0, 65).is_err());
        assert!(write_bits(&mut [0; 16], 0, 65, 0).is_err());
    }

    #[test]
    fn rejects_value_that_does_not_fit_and_preserves_output() {
        let mut output = [0xA5u8];
        let before = output;
        assert!(write_bits(&mut output, 0, 3, 8).is_err());
        assert_eq!(output, before);
    }

    #[test]
    fn region_bounds_are_enforced() {
        let region = BitRegion::new(3, 8).unwrap();
        assert_eq!(read_bits_in_region(&[0xB2], region, 3, 5).unwrap(), 18);
        assert!(read_bits_in_region(&[0xB2], region, 0, 3).is_err());

        let mut output = [0u8];
        assert!(write_bits_in_region(&mut output, region, 2, 2, 0).is_err());
        assert_eq!(output, [0]);
    }

    #[test]
    fn rejects_offset_overflow_before_indexing() {
        assert!(read_bits(&[0], usize::MAX, 1).is_err());
        assert!(write_bits(&mut [0], usize::MAX, 1, 0).is_err());
    }

    #[test]
    fn checked_capacity_rejects_overflow() {
        assert!(checked_bit_capacity(usize::MAX).is_err());
    }

    #[test]
    fn bit_workload_matches_shared_go_checksum() {
        assert_eq!(run_bit_workload(200_000).unwrap(), 0x456f_b17a_54ed_4a32);
    }

    #[test]
    fn descriptor_set_preserves_custom_field_options() {
        let bytes = std::fs::read("experiments/poc/fixtures/demo.descriptor.pb")
            .expect("CI generates the shared descriptor fixture with protoc");
        let pool = load_descriptor_set(&bytes).expect("descriptor pool loads");
        let extension = pool.get_extension_by_name("jiesheng.poc.wire_hint")
            .expect("custom extension is registered in the pool");
        let sample = pool.get_message_by_name("jiesheng.poc.Sample").unwrap();
        let id = sample.get_field_by_name("id").unwrap();
        let options = id.options();
        let option_value = options.get_extension(&extension);
        assert_eq!(
            option_value.as_ref(),
            &prost_reflect::Value::String("unsigned".to_string())
        );
    }
}
