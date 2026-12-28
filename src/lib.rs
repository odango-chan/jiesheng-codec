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


// Generic fixed-header interpreter POC. It consumes only structured Protobuf
// FieldOptions; the message name is selected by the caller/test harness.
use prost_reflect::{DynamicMessage, ExtensionDescriptor, FieldDescriptor, Kind, MessageDescriptor, ReflectMessage, Value};

#[derive(Clone)]
struct FixedHeaderField {
    descriptor: FieldDescriptor,
    bit_offset: usize,
    bit_width: u32,
    min_value: Option<u64>,
    max_value: Option<u64>,
}

pub struct FixedHeaderPlan {
    message: MessageDescriptor,
    fields: Vec<FixedHeaderField>,
    octets: usize,
}

fn metadata_u32(metadata: &DynamicMessage, name: &str) -> Option<u32> {
    let descriptor = metadata.descriptor().get_field_by_name(name)?;
    if !metadata.has_field(&descriptor) {
        return None;
    }
    match Some(metadata.get_field(&descriptor)).as_deref() {
        Some(Value::U32(value)) => Some(*value),
        _ => None,
    }
}

fn metadata_u64(metadata: &DynamicMessage, name: &str) -> Option<u64> {
    let descriptor = metadata.descriptor().get_field_by_name(name)?;
    if !metadata.has_field(&descriptor) {
        return None;
    }
    match Some(metadata.get_field(&descriptor)).as_deref() {
        Some(Value::U64(value)) => Some(*value),
        Some(Value::U32(value)) => Some(*value as u64),
        _ => None,
    }
}

fn metadata_enum(metadata: &DynamicMessage, name: &str) -> Option<i32> {
    let descriptor = metadata.descriptor().get_field_by_name(name)?;
    if !metadata.has_field(&descriptor) {
        return None;
    }
    match Some(metadata.get_field(&descriptor)).as_deref() {
        Some(Value::EnumNumber(value)) => Some(*value),
        _ => None,
    }
}

impl FixedHeaderPlan {
    pub fn compile(
        pool: &DescriptorPool,
        message_name: &str,
        extension_name: &str,
    ) -> Result<Self, String> {
        let message = pool
            .get_message_by_name(message_name)
            .ok_or_else(|| format!("message descriptor {message_name} not found"))?;
        let extension: ExtensionDescriptor = pool
            .get_extension_by_name(extension_name)
            .ok_or_else(|| format!("field option extension {extension_name} not found"))?;

        struct RawField {
            order: u32,
            role: i32,
            format: i32,
            descriptor: FieldDescriptor,
            bit_octet: Option<u32>,
            bit_msb: Option<u32>,
            bit_width: Option<u32>,
            min_octets: Option<u32>,
            max_octets: Option<u32>,
            min_value: Option<u64>,
            max_value: Option<u64>,
        }

        let mut raw_fields = Vec::new();
        let mut orders = std::collections::BTreeSet::new();
        for field in message.fields() {
            let options = field.options();
            let option = options.get_extension(&extension);
            let metadata = match option.as_ref() {
                Value::Message(metadata) => metadata,
                _ => continue,
            };
            let role = metadata_enum(metadata, "wire_role").unwrap_or(0);
            let format = metadata_enum(metadata, "format").unwrap_or(0);
            let order = metadata_u32(metadata, "encoding_order")
                .ok_or_else(|| format!("{}.{} has no encoding_order", message_name, field.name()))?;
            if !orders.insert(order) {
                return Err(format!("duplicate fixed-header encoding_order {order}"));
            }
            raw_fields.push(RawField {
                order,
                role,
                format,
                descriptor: field,
                bit_octet: metadata_u32(metadata, "bit_octet"),
                bit_msb: metadata_u32(metadata, "bit_msb"),
                bit_width: metadata_u32(metadata, "bit_width"),
                min_octets: metadata_u32(metadata, "value_min_octets"),
                max_octets: metadata_u32(metadata, "value_max_octets"),
                min_value: metadata_u64(metadata, "value_min"),
                max_value: metadata_u64(metadata, "value_max"),
            });
        }
        raw_fields.sort_by_key(|field| field.order);
        let raw_fields: Vec<_> = raw_fields.into_iter()
            .take_while(|field| field.role == 1 || field.role == 2 || (field.role == 3 && field.format == 1))
            .collect();
        if raw_fields.is_empty() {
            return Err(format!("message {message_name} has no leading fixed-header fields"));
        }

        let mut fields = Vec::with_capacity(raw_fields.len());
        let mut cursor = 0usize;
        for raw in raw_fields {
            let (bit_offset, width) = match (raw.bit_octet, raw.bit_width) {
                (Some(octet), Some(width)) => {
                    let msb = raw.bit_msb.unwrap_or(8);
                    if octet == 0 || msb == 0 || msb > 8 || width == 0 || width > 64 {
                        return Err(format!("{}.{} has invalid bit coordinates", message_name, raw.descriptor.name()));
                    }
                    (((octet as usize - 1) * 8) + (8 - msb) as usize, width)
                }
                (None, None) => {
                    let min = raw.min_octets
                        .ok_or_else(|| format!("{}.{} has no fixed width", message_name, raw.descriptor.name()))?;
                    let max = raw.max_octets.unwrap_or(min);
                    if min == 0 || min != max || min > 8 {
                        return Err(format!("{}.{} is not a fixed scalar width", message_name, raw.descriptor.name()));
                    }
                    (cursor, min * 8)
                }
                _ => return Err(format!("{}.{} has incomplete bit coordinates", message_name, raw.descriptor.name())),
            };
            if !matches!(raw.descriptor.kind(), Kind::Enum(_) | Kind::Uint32 | Kind::Uint64) {
                return Err(format!("{}.{} has unsupported fixed-header scalar kind {:?}", message_name, raw.descriptor.name(), raw.descriptor.kind()));
            }
            let end = bit_offset.checked_add(width as usize)
                .ok_or_else(|| format!("{}.{} bit range overflows", message_name, raw.descriptor.name()))?;
            cursor = cursor.max(end);
            fields.push(FixedHeaderField {
                descriptor: raw.descriptor,
                bit_offset,
                bit_width: width,
                min_value: raw.min_value,
                max_value: raw.max_value,
            });
        }

        let octets = (cursor + 7) / 8;
        let mut occupied = vec![false; octets * 8];
        for field in &fields {
            let end = field.bit_offset + field.bit_width as usize;
            if end > occupied.len() {
                return Err(format!("{}.{} exceeds compiled header size", message_name, field.descriptor.name()));
            }
            for bit in field.bit_offset..end {
                if occupied[bit] {
                    return Err(format!("fixed-header bit overlap at bit {bit}"));
                }
                occupied[bit] = true;
            }
        }
        if occupied.iter().any(|bit| !bit) {
            return Err(format!("message {message_name} fixed header contains an unmapped bit"));
        }

        Ok(Self { message, fields, octets })
    }

    pub fn message_descriptor(&self) -> &MessageDescriptor {
        &self.message
    }

    pub fn octets(&self) -> usize {
        self.octets
    }

    pub fn encode(&self, message: &DynamicMessage) -> Result<Vec<u8>, String> {
        if message.descriptor().full_name() != self.message.full_name() {
            return Err("message descriptor does not match fixed-header plan".to_string());
        }
        let mut out = vec![0u8; self.octets];
        for field in &self.fields {
            let value = match (field.descriptor.kind(), message.get_field(&field.descriptor).as_ref()) {
                (Kind::Enum(_), Value::EnumNumber(value)) if *value >= 0 => *value as u64,
                (Kind::Uint32, Value::U32(value)) => *value as u64,
                (Kind::Uint64, Value::U64(value)) => *value,
                (_, other) => return Err(format!("{}.{} has incompatible value {:?}", self.message.full_name(), field.descriptor.name(), other)),
            };
            if field.bit_width < 64 && value >= (1u64 << field.bit_width) {
                return Err(format!("{}.{} value does not fit {} bits", self.message.full_name(), field.descriptor.name(), field.bit_width));
            }
            if field.min_value.is_some_and(|min| value < min) || field.max_value.is_some_and(|max| value > max) {
                return Err(format!("{}.{} value is outside declared range", self.message.full_name(), field.descriptor.name()));
            }
            write_bits(&mut out, field.bit_offset, field.bit_width, value)
                .map_err(|error| error.to_string())?;
        }
        Ok(out)
    }

    pub fn decode(&self, bytes: &[u8]) -> Result<DynamicMessage, String> {
        if bytes.len() != self.octets {
            return Err(format!("fixed header requires {} octets, got {}", self.octets, bytes.len()));
        }
        let mut message = DynamicMessage::new(self.message.clone());
        for field in &self.fields {
            let value = read_bits(bytes, field.bit_offset, field.bit_width)
                .map_err(|error| error.to_string())?;
            if field.min_value.is_some_and(|min| value < min) || field.max_value.is_some_and(|max| value > max) {
                return Err(format!("{}.{} decoded value is outside declared range", self.message.full_name(), field.descriptor.name()));
            }
            let reflected = match field.descriptor.kind() {
                Kind::Enum(_) => Value::EnumNumber(value as i32),
                Kind::Uint32 => Value::U32(value as u32),
                Kind::Uint64 => Value::U64(value),
                _ => return Err(format!("unsupported fixed-header scalar kind {:?}", field.descriptor.kind())),
            };
            message.set_field(&field.descriptor, reflected);
        }
        Ok(message)
    }
}
