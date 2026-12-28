use prost_reflect::DescriptorPool;

pub const BIT_FIELDS: [(usize, u32); 12] = [
    (0, 3), (3, 5), (8, 6), (14, 10), (24, 12), (36, 16),
    (52, 24), (76, 32), (108, 7), (115, 9), (124, 11), (135, 13),
];

pub fn read_bits(data: &[u8], start: usize, width: u32) -> Result<u64, &'static str> {
    if width > 64 {
        return Err("bit width exceeds 64");
    }
    if start.checked_add(width as usize).ok_or("bit offset overflow")? > data.len() * 8 {
        return Err("bit field exceeds input");
    }
    let mut value = 0u64;
    for bit in 0..width as usize {
        let absolute = start + bit;
        let octet = data[absolute / 8];
        let bit_from_msb = absolute % 8;
        if octet & (1 << (7 - bit_from_msb)) != 0 {
            value |= 1u64 << (width as usize - 1 - bit);
        }
    }
    Ok(value)
}

pub fn write_bits(data: &mut [u8], start: usize, width: u32, value: u64) -> Result<(), &'static str> {
    if width > 64 {
        return Err("bit width exceeds 64");
    }
    if start.checked_add(width as usize).ok_or("bit offset overflow")? > data.len() * 8 {
        return Err("bit field exceeds output");
    }
    for bit in 0..width as usize {
        let absolute = start + bit;
        let mask = 1u8 << (7 - (absolute % 8));
        let source_bit = (value >> (width as usize - 1 - bit)) & 1;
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
    fn rejects_out_of_bounds_and_oversized_width() {
        assert!(read_bits(&[0], 1, 8).is_err());
        assert!(read_bits(&[0; 16], 0, 65).is_err());
        assert!(write_bits(&mut [0u8; 1], 0, 9, 0).is_err());
    }

    #[test]
    fn bit_workload_matches_shared_go_checksum() {
        assert_eq!(run_bit_workload(200_000).unwrap(), 0x456f_b17a_54ed_4a32);
    }

    #[test]
    fn descriptor_set_preserves_custom_field_options() {
        let bytes = std::fs::read("fixtures/demo.descriptor.pb")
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
