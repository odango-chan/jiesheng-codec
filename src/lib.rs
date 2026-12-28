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
    role: i32,
    bit_offset: usize,
    bit_width: u32,
    min_value: Option<u64>,
    max_value: Option<u64>,
    value_plan: Option<ValuePlan>,
}

#[derive(Clone)]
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
            let order = metadata_u32(metadata, "encoding_order")
                .ok_or_else(|| format!("{}.{} has no encoding_order", message_name, field.name()))?;
            if !orders.insert(order) {
                return Err(format!("duplicate fixed-header encoding_order {order}"));
            }
            raw_fields.push(RawField {
                order,
                role,
                format: metadata_enum(metadata, "format").unwrap_or(0),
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
            .take_while(|field| field.role == 1 || field.role == 2 || (field.role == 3 && field.format == 1 && field.bit_octet.is_some()))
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
            if !matches!(raw.descriptor.kind(), Kind::Enum(_) | Kind::Uint32 | Kind::Uint64 | Kind::Message(_)) {
                return Err(format!("{}.{} has unsupported fixed-header field kind {:?}", message_name, raw.descriptor.name(), raw.descriptor.kind()));
            }
            let end = bit_offset.checked_add(width as usize)
                .ok_or_else(|| format!("{}.{} bit range overflows", message_name, raw.descriptor.name()))?;
            cursor = cursor.max(end);
            let value_plan = match raw.descriptor.kind() {
                Kind::Message(value_descriptor) => Some(ValuePlan::compile(value_descriptor, &extension)?),
                _ => None,
            };
            if value_plan.as_ref().is_some_and(|plan| plan.bit_width != width) {
                return Err(format!("{}.{} nested value bit width does not match parent field", message_name, raw.descriptor.name()));
            }
            fields.push(FixedHeaderField {
                descriptor: raw.descriptor,
                role: raw.role,
                bit_offset,
                bit_width: width,
                min_value: raw.min_value,
                max_value: raw.max_value,
                value_plan,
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
                (Kind::Message(_), Value::Message(nested)) => {
                    let plan = field.value_plan.as_ref().ok_or_else(|| "nested header value has no compiled plan".to_string())?;
                    let nested_bytes = plan.encode(nested)?;
                    read_bits(&nested_bytes, plan.bit_start, plan.bit_width).map_err(|e| e.to_string())?
                }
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
                Kind::Message(_) => {
                    let plan = field.value_plan.as_ref().ok_or_else(|| "nested header value has no compiled plan".to_string())?;
                    let mut nested_bytes = vec![0u8; plan.octets];
                    write_bits(&mut nested_bytes, plan.bit_start, plan.bit_width, value).map_err(|e| e.to_string())?;
                    Value::Message(plan.decode(&nested_bytes)?)
                }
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


// Minimal metadata-driven NAS message path for the POC. It deliberately
// supports only fixed mandatory V fields whose value part is a flat scalar
// message. Unsupported layouts fail closed; this is not a production Codec.
#[derive(Clone)]
struct ValueScalarField {
    descriptor: FieldDescriptor,
    bit_offset: usize,
    bit_width: u32,
    min_value: Option<u64>,
    max_value: Option<u64>,
}

#[derive(Clone)]
struct ValuePlan {
    message: MessageDescriptor,
    fields: Vec<ValueScalarField>,
    octets: usize,
    bit_start: usize,
    bit_width: u32,
}

impl ValuePlan {
    fn compile(
        message: MessageDescriptor,
        nas_extension: &ExtensionDescriptor,
    ) -> Result<Self, String> {
        let mut raw = Vec::new();
        let mut orders = std::collections::BTreeSet::new();
        for field in message.fields() {
            if field.is_list() || matches!(field.kind(), Kind::Message(_)) {
                // Repeated and nested value structures are outside this first
                // bounded slice. The comparison will add them only when needed.
                return Err(format!("{}.{} is not a flat scalar value field", message.full_name(), field.name()));
            }
            let options = field.options();
            let option = options.get_extension(nas_extension);
            let metadata = match option.as_ref() {
                Value::Message(metadata) => metadata,
                _ => return Err(format!("{}.{} has no NAS field metadata", message.full_name(), field.name())),
            };
            let order = metadata_u32(metadata, "encoding_order")
                .ok_or_else(|| format!("{}.{} has no encoding_order", message.full_name(), field.name()))?;
            if !orders.insert(order) {
                return Err(format!("{}.{} has duplicate encoding_order {order}", message.full_name(), field.name()));
            }
            let octet = metadata_u32(metadata, "bit_octet")
                .ok_or_else(|| format!("{}.{} has no bit_octet", message.full_name(), field.name()))?;
            let msb = metadata_u32(metadata, "bit_msb").unwrap_or(8);
            let width = metadata_u32(metadata, "bit_width")
                .ok_or_else(|| format!("{}.{} has no bit_width", message.full_name(), field.name()))?;
            if octet == 0 || msb == 0 || msb > 8 || width == 0 || width > 64 {
                return Err(format!("{}.{} has invalid bit coordinates", message.full_name(), field.name()));
            }
            raw.push((
                order,
                field,
                ((octet as usize - 1) * 8) + (8 - msb) as usize,
                width,
                metadata_u64(metadata, "value_min"),
                metadata_u64(metadata, "value_max"),
            ));
        }
        raw.sort_by_key(|item| item.0);
        if raw.is_empty() {
            return Err(format!("{} has no scalar value fields", message.full_name()));
        }
        let mut fields = Vec::with_capacity(raw.len());
        let mut min_bit = usize::MAX;
        let mut max_bit = 0usize;
        for (_, descriptor, bit_offset, bit_width, min_value, max_value) in raw {
            min_bit = min_bit.min(bit_offset);
            if !matches!(descriptor.kind(), Kind::Enum(_) | Kind::Uint32 | Kind::Uint64 | Kind::Bool) {
                return Err(format!("{}.{} has unsupported scalar kind {:?}", message.full_name(), descriptor.name(), descriptor.kind()));
            }
            let end = bit_offset.checked_add(bit_width as usize)
                .ok_or_else(|| format!("{}.{} bit range overflow", message.full_name(), descriptor.name()))?;
            max_bit = max_bit.max(end);
            fields.push(ValueScalarField { descriptor, bit_offset, bit_width, min_value, max_value });
        }
        let octets = (max_bit + 7) / 8;
        let mut occupied = vec![false; octets * 8];
        for field in &fields {
            for bit in field.bit_offset..field.bit_offset + field.bit_width as usize {
                if occupied[bit] {
                    return Err(format!("{} value layout overlaps at bit {bit}", message.full_name()));
                }
                occupied[bit] = true;
            }
        }
        let bit_width = (max_bit - min_bit) as u32;
        Ok(Self { message, fields, octets, bit_start: min_bit, bit_width })
    }

    fn encode(&self, message: &DynamicMessage) -> Result<Vec<u8>, String> {
        if message.descriptor().full_name() != self.message.full_name() {
            return Err("nested value descriptor does not match its plan".to_string());
        }
        let mut out = vec![0u8; self.octets];
        for field in &self.fields {
            let value = match (field.descriptor.kind(), message.get_field(&field.descriptor).as_ref()) {
                (Kind::Enum(_), Value::EnumNumber(value)) if *value >= 0 => *value as u64,
                (Kind::Uint32, Value::U32(value)) => *value as u64,
                (Kind::Uint64, Value::U64(value)) => *value,
                (Kind::Bool, Value::Bool(value)) => u64::from(*value),
                (_, other) => return Err(format!("{}.{} has incompatible value {:?}", self.message.full_name(), field.descriptor.name(), other)),
            };
            if field.bit_width < 64 && value >= (1u64 << field.bit_width) {
                return Err(format!("{}.{} does not fit {} bits", self.message.full_name(), field.descriptor.name(), field.bit_width));
            }
            if field.min_value.is_some_and(|min| value < min) || field.max_value.is_some_and(|max| value > max) {
                return Err(format!("{}.{} is outside its declared range", self.message.full_name(), field.descriptor.name()));
            }
            write_bits(&mut out, field.bit_offset, field.bit_width, value)
                .map_err(|error| error.to_string())?;
        }
        Ok(out)
    }

    fn decode(&self, bytes: &[u8]) -> Result<DynamicMessage, String> {
        if bytes.len() != self.octets {
            return Err(format!("{} value requires {} octets, got {}", self.message.full_name(), self.octets, bytes.len()));
        }
        let mut message = DynamicMessage::new(self.message.clone());
        for field in &self.fields {
            let value = read_bits(bytes, field.bit_offset, field.bit_width)
                .map_err(|error| error.to_string())?;
            if field.min_value.is_some_and(|min| value < min) || field.max_value.is_some_and(|max| value > max) {
                return Err(format!("{}.{} decoded value is outside its declared range", self.message.full_name(), field.descriptor.name()));
            }
            let reflected = match field.descriptor.kind() {
                Kind::Enum(_) => Value::EnumNumber(value as i32),
                Kind::Uint32 => Value::U32(value as u32),
                Kind::Uint64 => Value::U64(value),
                Kind::Bool => Value::Bool(value != 0),
                kind => return Err(format!("unsupported nested scalar kind {kind:?}")),
            };
            message.set_field(&field.descriptor, reflected);
        }
        Ok(message)
    }
}

#[derive(Clone)]
struct MandatoryVField {
    descriptor: FieldDescriptor,
    min_octets: usize,
    max_octets: usize,
    value_plan: ValuePlan,
}

#[derive(Clone)]
struct MandatoryLvField {
    descriptor: FieldDescriptor,
    value_message: MessageDescriptor,
    value_field: FieldDescriptor,
    min_octets: usize,
    max_octets: usize,
}

#[derive(Clone)]
struct NasMessagePlan {
    header: FixedHeaderPlan,
    mandatory_v: Vec<MandatoryVField>,
    mandatory_lv: Vec<MandatoryLvField>,
    optional_fields: Vec<FieldDescriptor>,
    epd: u32,
    message_type: u32,
    epd_offset: usize,
    epd_width: u32,
    message_type_offset: usize,
    message_type_width: u32,
}

impl NasMessagePlan {
    fn compile(
        pool: &DescriptorPool,
        message_name: &str,
        nas_extension: &ExtensionDescriptor,
        message_extension: &ExtensionDescriptor,
    ) -> Result<Self, String> {
        let descriptor = pool.get_message_by_name(message_name)
            .ok_or_else(|| format!("NAS message {message_name} not found"))?;
        let message_options = descriptor.options();
        let message_option = message_options.get_extension(message_extension);
        let message_metadata = match message_option.as_ref() {
            Value::Message(metadata) => metadata,
            _ => return Err(format!("{message_name} has no nas_message metadata")),
        };
        let epd = metadata_u32(message_metadata, "extended_protocol_discriminator")
            .ok_or_else(|| format!("{message_name} has no EPD metadata"))?;
        let message_type = metadata_u32(message_metadata, "message_type_code")
            .ok_or_else(|| format!("{message_name} has no message type metadata"))?;

        let header = FixedHeaderPlan::compile(pool, message_name, "nascodec.v1.nas")?;
        let find_selector = |code: u32, label: &str| -> Result<(usize, u32), String> {
            header.fields.iter().find_map(|field| {
                if field.role != 1 { return None; }
                match field.descriptor.kind() {
                    Kind::Enum(enumeration) if enumeration.values().any(|value| value.number() == code as i32) =>
                        Some((field.bit_offset, field.bit_width)),
                    _ => None,
                }
            }).ok_or_else(|| format!("{message_name} has no header enum field for {label} value {code}"))
        };
        let (epd_offset, epd_width) = find_selector(epd, "EPD")?;
        let (message_type_offset, message_type_width) = find_selector(message_type, "message type")?;

        let mut mandatory_v = Vec::new();
        let mut mandatory_lv = Vec::new();
        let mut optional_fields = Vec::new();
        let mut ordered = Vec::new();
        for field in descriptor.fields() {
            let options = field.options();
            let option = options.get_extension(nas_extension);
            let metadata = match option.as_ref() {
                Value::Message(metadata) => metadata,
                _ => return Err(format!("{message_name}.{} has no NAS field metadata", field.name())),
            };
            let role = metadata_enum(metadata, "wire_role").unwrap_or(0);
            let format = metadata_enum(metadata, "format").unwrap_or(0);
            let order = metadata_u32(metadata, "encoding_order")
                .ok_or_else(|| format!("{message_name}.{} has no encoding_order", field.name()))?;
            if role == 4 {
                optional_fields.push(field.clone());
            }
            if role == 3 && (format == 1 || format == 4) {
                ordered.push((order, field, metadata.clone(), format));
            }
        }
        ordered.sort_by_key(|item| item.0);
        for (_, field, metadata, format) in ordered {
            if format == 1 {
                // Bit-addressed mandatory V fields are embedded in the shared header
                // octet by FixedHeaderPlan. Only sequential V values are appended.
                if metadata_u32(&metadata, "bit_octet").is_some() { continue; }
                let value_message = match field.kind() {
                    Kind::Message(descriptor) => descriptor,
                    _ => return Err(format!("{message_name}.{} must be a message-typed mandatory V field in this POC slice", field.name())),
                };
                let min_octets = metadata_u32(&metadata, "value_min_octets")
                    .ok_or_else(|| format!("{message_name}.{} has no value_min_octets", field.name()))? as usize;
                let max_octets = metadata_u32(&metadata, "value_max_octets").unwrap_or(min_octets as u32) as usize;
                if min_octets == 0 || min_octets != max_octets {
                    return Err(format!("{message_name}.{} is not a fixed-width mandatory V value", field.name()));
                }
                let value_plan = ValuePlan::compile(value_message, nas_extension)?;
                if value_plan.octets != min_octets {
                    return Err(format!("{message_name}.{} declares {min_octets} octets but its value plan occupies {}", field.name(), value_plan.octets));
                }
                mandatory_v.push(MandatoryVField { descriptor: field, min_octets, max_octets, value_plan });
            } else {
                let length_octets = metadata_enum(&metadata, "length_indicator")
                    .ok_or_else(|| format!("{message_name}.{} has no length_indicator", field.name()))?;
                if length_octets != 1 {
                    return Err(format!("{message_name}.{} is not a one-octet LV field", field.name()));
                }
                let min_octets = metadata_u32(&metadata, "value_min_octets")
                    .ok_or_else(|| format!("{message_name}.{} has no value_min_octets", field.name()))? as usize;
                let max_octets = metadata_u32(&metadata, "value_max_octets")
                    .ok_or_else(|| format!("{message_name}.{} has no value_max_octets", field.name()))? as usize;
                if min_octets == 0 || min_octets > max_octets || max_octets > 255 {
                    return Err(format!("{message_name}.{} has invalid one-octet LV bounds", field.name()));
                }
                let value_message = match field.kind() {
                    Kind::Message(descriptor) => descriptor,
                    _ => return Err(format!("{message_name}.{} LV field must be a message", field.name())),
                };
                let byte_fields: Vec<_> = value_message.fields().filter(|f| matches!(f.kind(), Kind::Bytes) && !f.is_list()).collect();
                if byte_fields.len() != 1 || value_message.fields().count() != 1 {
                    return Err(format!("{message_name}.{} LV value must contain exactly one opaque bytes field", field.name()));
                }
                mandatory_lv.push(MandatoryLvField { descriptor: field, value_message, value_field: byte_fields[0].clone(), min_octets, max_octets });
            }
        }

        Ok(Self {
            header, mandatory_v, mandatory_lv, optional_fields, epd, message_type,
            epd_offset, epd_width, message_type_offset, message_type_width,
        })
    }

    fn encode(&self, message: &DynamicMessage) -> Result<Vec<u8>, String> {
        if message.descriptor().full_name() != self.header.message.full_name() {
            return Err("message descriptor does not match NAS message plan".to_string());
        }
        for field in &self.optional_fields {
            if message.has_field(field) {
                return Err(format!("{}.{} optional IE framing is outside this POC slice", self.header.message.full_name(), field.name()));
            }
        }
        let mut out = self.header.encode(message)?;
        for field in &self.mandatory_v {
            if !message.has_field(&field.descriptor) {
                return Err(format!("{}.{} mandatory V field is absent", self.header.message.full_name(), field.descriptor.name()));
            }
            let field_value = message.get_field(&field.descriptor);
            let nested = match field_value.as_ref() {
                Value::Message(value) => value,
                other => return Err(format!("{}.{} has incompatible nested value {:?}", self.header.message.full_name(), field.descriptor.name(), other)),
            };
            let value = field.value_plan.encode(nested)?;
            if value.len() < field.min_octets || value.len() > field.max_octets {
                return Err(format!("{}.{} value length is outside declared bounds", self.header.message.full_name(), field.descriptor.name()));
            }
            out.extend_from_slice(&value);
        }
        for field in &self.mandatory_lv {
            if !message.has_field(&field.descriptor) {
                return Err(format!("{}.{} mandatory LV field is absent", self.header.message.full_name(), field.descriptor.name()));
            }
            let nested_value = message.get_field(&field.descriptor);
            let nested = match nested_value.as_ref() {
                Value::Message(value) => value,
                other => return Err(format!("{}.{} has incompatible LV value {:?}", self.header.message.full_name(), field.descriptor.name(), other)),
            };
            let payload_value = nested.get_field(&field.value_field);
            let value = match payload_value.as_ref() {
                Value::Bytes(value) => value,
                other => return Err(format!("{}.{} LV payload is not bytes: {:?}", self.header.message.full_name(), field.descriptor.name(), other)),
            };
            if value.len() < field.min_octets || value.len() > field.max_octets || value.len() > 255 {
                return Err(format!("{}.{} LV payload length is outside declared bounds", self.header.message.full_name(), field.descriptor.name()));
            }
            out.push(value.len() as u8);
            out.extend_from_slice(value);
        }
        Ok(out)
    }

    fn decode(&self, bytes: &[u8]) -> Result<DynamicMessage, String> {
        if bytes.len() < self.header.octets {
            return Err(format!("NAS message header requires {} octets, got {}", self.header.octets, bytes.len()));
        }
        let mut message = self.header.decode(&bytes[..self.header.octets])?;
        let mut cursor = self.header.octets;
        for field in &self.mandatory_v {
            if bytes.len() < cursor + field.min_octets {
                return Err(format!("{}.{} mandatory V value is truncated", self.header.message.full_name(), field.descriptor.name()));
            }
            let end = cursor + field.min_octets;
            let value = field.value_plan.decode(&bytes[cursor..end])?;
            message.set_field(&field.descriptor, Value::Message(value));
            cursor = end;
        }
        for field in &self.mandatory_lv {
            if cursor >= bytes.len() {
                return Err(format!("{}.{} LV length octet is truncated", self.header.message.full_name(), field.descriptor.name()));
            }
            let length = bytes[cursor] as usize;
            cursor += 1;
            if length < field.min_octets || length > field.max_octets {
                return Err(format!("{}.{} LV length {length} is outside {}..={}", self.header.message.full_name(), field.descriptor.name(), field.min_octets, field.max_octets));
            }
            let end = cursor.checked_add(length).ok_or_else(|| "LV length overflow".to_string())?;
            if end > bytes.len() {
                return Err(format!("{}.{} LV payload is truncated: declared {length}, remaining {}", self.header.message.full_name(), field.descriptor.name(), bytes.len() - cursor));
            }
            let mut value_message = DynamicMessage::new(field.value_message.clone());
            value_message.set_field(&field.value_field, Value::Bytes(bytes[cursor..end].to_vec().into()));
            message.set_field(&field.descriptor, Value::Message(value_message));
            cursor = end;
        }
        if cursor != bytes.len() {
            return Err(format!("{} trailing octets remain; optional IE framing is not implemented in this POC slice", bytes.len() - cursor));
        }
        Ok(message)
    }
}

pub struct NasDispatchPlan {
    messages: std::collections::HashMap<(u32, u32), NasMessagePlan>,
    epd_offset: usize,
    epd_width: u32,
    message_type_offset: usize,
    message_type_width: u32,
}

impl NasDispatchPlan {
    pub fn compile(
        pool: &DescriptorPool,
        message_names: &[&str],
        nas_extension_name: &str,
        message_extension_name: &str,
    ) -> Result<Self, String> {
        if message_names.is_empty() {
            return Err("at least one NAS message name is required".to_string());
        }
        let nas_extension = pool.get_extension_by_name(nas_extension_name)
            .ok_or_else(|| format!("field option extension {nas_extension_name} not found"))?;
        let message_extension = pool.get_extension_by_name(message_extension_name)
            .ok_or_else(|| format!("message option extension {message_extension_name} not found"))?;
        let mut messages = std::collections::HashMap::new();
        let mut common_offsets: Option<(usize, u32, usize, u32)> = None;
        for name in message_names {
            let plan = NasMessagePlan::compile(pool, name, &nas_extension, &message_extension)?;
            let offsets = (plan.epd_offset, plan.epd_width, plan.message_type_offset, plan.message_type_width);
            if let Some(expected) = common_offsets {
                if expected != offsets {
                    return Err("selected NAS messages do not share a common EPD/message-type selector layout".to_string());
                }
            } else {
                common_offsets = Some(offsets);
            }
            let key = (plan.epd, plan.message_type);
            if messages.insert(key, plan).is_some() {
                return Err(format!("duplicate NAS dispatch key EPD/message type {key:?}"));
            }
        }
        let (epd_offset, epd_width, message_type_offset, message_type_width) = common_offsets.unwrap();
        Ok(Self { messages, epd_offset, epd_width, message_type_offset, message_type_width })
    }

    pub fn decode(&self, bytes: &[u8]) -> Result<DynamicMessage, String> {
        let epd = read_bits(bytes, self.epd_offset, self.epd_width)
            .map_err(|error| format!("cannot read NAS EPD: {error}"))? as u32;
        let message_type = read_bits(bytes, self.message_type_offset, self.message_type_width)
            .map_err(|error| format!("cannot read NAS message type: {error}"))? as u32;
        let plan = self.messages.get(&(epd, message_type))
            .ok_or_else(|| format!("unsupported NAS dispatch key EPD=0x{epd:02X}, message_type=0x{message_type:02X}"))?;
        plan.decode(bytes)
    }

    pub fn encode(&self, message: &DynamicMessage) -> Result<Vec<u8>, String> {
        let plan = self.messages.values().find(|plan| plan.header.message.full_name() == message.descriptor().full_name())
            .ok_or_else(|| format!("NAS message {} is not registered in this dispatch plan", message.descriptor().full_name()))?;
        plan.encode(message)
    }

    pub fn message_count(&self) -> usize {
        self.messages.len()
    }
}

#[cfg(test)]
mod nas_dispatch_tests {
    use super::*;
    use prost_reflect::{DynamicMessage, ReflectMessage, Value};

    fn nas_pool() -> DescriptorPool {
        let bytes = std::fs::read("fixtures/nas_schema.descriptor.pb")
            .expect("CI downloads the pinned NAS DescriptorSet before cargo test");
        load_descriptor_set(&bytes).expect("NAS DescriptorSet loads")
    }

    #[test]
    fn metadata_dispatch_and_mandatory_v_round_trip_authentication_failure() {
        let pool = nas_pool();
        let dispatch = NasDispatchPlan::compile(
            &pool,
            &["ca.protocol.nas.v1.AuthenticationReject", "ca.protocol.nas.v1.AuthenticationFailure"],
            "nascodec.v1.nas",
            "nascodec.v1.nas_message",
        ).expect("compile NAS dispatch plan");
        assert_eq!(dispatch.message_count(), 2);
        let reject_wire = [0x7e, 0x00, 0x58];
        let decoded_reject = dispatch.decode(&reject_wire).unwrap();
        assert_eq!(decoded_reject.descriptor().full_name(), "ca.protocol.nas.v1.AuthenticationReject");
        assert_eq!(dispatch.encode(&decoded_reject).unwrap(), reject_wire,
            "AuthenticationReject descriptor dispatch must re-encode exact bytes");

        let descriptor = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationFailure").unwrap();
        let mut message = DynamicMessage::new(descriptor.clone());
        for (name, value) in [
            ("extended_protocol_discriminator", 126),
            ("security_header_type", 0),
            ("message_type", 89),
        ] {
            let field = descriptor.get_field_by_name(name).unwrap();
            message.set_field(&field, Value::EnumNumber(value));
        }
        let spare = descriptor.get_field_by_name("spare_half_octet").unwrap();
        message.set_field(&spare, Value::U32(0));

        let cause_field = descriptor.get_field_by_name("five_gmm_cause").unwrap();
        let cause_descriptor = match cause_field.kind() {
            Kind::Message(descriptor) => descriptor,
            other => panic!("unexpected cause field kind {other:?}"),
        };
        let mut cause = DynamicMessage::new(cause_descriptor);
        let cause_value = cause.descriptor().get_field_by_name("cause_value").unwrap();
        cause.set_field(&cause_value, Value::EnumNumber(20));
        message.set_field(&cause_field, Value::Message(cause));

        let expected = [0x7e, 0x00, 0x59, 0x14];
        assert_eq!(dispatch.encode(&message).unwrap(), expected);
        let decoded = dispatch.decode(&expected).unwrap();
        assert_eq!(decoded.descriptor().full_name(), "ca.protocol.nas.v1.AuthenticationFailure");
        let decoded_cause = decoded.get_field(&cause_field);
        let decoded_cause = match decoded_cause.as_ref() {
            Value::Message(value) => value,
            other => panic!("unexpected cause value {other:?}"),
        };
        assert_eq!(decoded_cause.get_field(&cause_value).as_ref(), &Value::EnumNumber(20));
        assert_eq!(dispatch.encode(&decoded).unwrap(), expected);

        assert!(dispatch.decode(&expected[..3]).is_err(), "mandatory V truncation must fail");
        assert!(dispatch.decode(&[0x7e, 0x00, 0x59, 0x14, 0x00]).is_err(), "unimplemented trailing IE data must fail closed");
        assert!(dispatch.decode(&[0x7e, 0x00, 0x57, 0x14]).is_err(), "unknown message type must fail");
    }
    #[test]
    fn metadata_dispatch_and_mandatory_v_lv_round_trip_authentication_request() {
        let pool = nas_pool();
        let dispatch = NasDispatchPlan::compile(
            &pool,
            &["ca.protocol.nas.v1.AuthenticationRequest"],
            "nascodec.v1.nas",
            "nascodec.v1.nas_message",
        ).expect("compile AuthenticationRequest dispatch");

        let descriptor = pool.get_message_by_name("ca.protocol.nas.v1.AuthenticationRequest").unwrap();
        let mut message = DynamicMessage::new(descriptor.clone());
        for (name, value) in [
            ("extended_protocol_discriminator", 126),
            ("security_header_type", 0),
            ("message_type", 86),
        ] {
            let field = descriptor.get_field_by_name(name).unwrap();
            message.set_field(&field, Value::EnumNumber(value));
        }
        for name in ["spare_half_octet", "spare_half_octet_2"] {
            let field = descriptor.get_field_by_name(name).unwrap();
            message.set_field(&field, Value::U32(0));
        }

        let ng_field = descriptor.get_field_by_name("ng_ksi").unwrap();
        let ng_descriptor = match ng_field.kind() {
            Kind::Message(value) => value,
            other => panic!("unexpected NG-KSI kind {other:?}"),
        };
        let mut ng = DynamicMessage::new(ng_descriptor);
        let key_set = ng.descriptor().get_field_by_name("nas_key_set_identifier").unwrap();
        let tsc = ng.descriptor().get_field_by_name("tsc").unwrap();
        ng.set_field(&key_set, Value::U32(0));
        ng.set_field(&tsc, Value::Bool(false));
        message.set_field(&ng_field, Value::Message(ng));

        let abba_field = descriptor.get_field_by_name("abba").unwrap();
        let abba_descriptor = match abba_field.kind() {
            Kind::Message(value) => value,
            other => panic!("unexpected ABBA kind {other:?}"),
        };
        let mut abba = DynamicMessage::new(abba_descriptor);
        let abba_value = abba.descriptor().get_field_by_name("value").unwrap();
        abba.set_field(&abba_value, Value::Bytes(vec![0x00, 0x00].into()));
        message.set_field(&abba_field, Value::Message(abba));

        let expected = [0x7e, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00];
        assert_eq!(dispatch.encode(&message).unwrap(), expected);
        let decoded = dispatch.decode(&expected).unwrap();
        assert_eq!(decoded.descriptor().full_name(), "ca.protocol.nas.v1.AuthenticationRequest");

        let decoded_ng_value = decoded.get_field(&ng_field);
        let decoded_ng = match decoded_ng_value.as_ref() {
            Value::Message(value) => value,
            other => panic!("unexpected decoded NG-KSI {other:?}"),
        };
        assert_eq!(decoded_ng.get_field(&key_set).as_ref(), &Value::U32(0));
        assert_eq!(decoded_ng.get_field(&tsc).as_ref(), &Value::Bool(false));
        let decoded_spare = descriptor.get_field_by_name("spare_half_octet_2").unwrap();
        assert_eq!(decoded.get_field(&decoded_spare).as_ref(), &Value::U32(0));

        let decoded_abba_value = decoded.get_field(&abba_field);
        let decoded_abba = match decoded_abba_value.as_ref() {
            Value::Message(value) => value,
            other => panic!("unexpected decoded ABBA {other:?}"),
        };
        assert_eq!(decoded_abba.get_field(&abba_value).as_ref(), &Value::Bytes(vec![0x00, 0x00].into()));
        assert_eq!(dispatch.encode(&decoded).unwrap(), expected);

        let malformed: &[&[u8]] = &[
            &[0x7e, 0x00, 0x56, 0x00],
            &[0x7e, 0x00, 0x56, 0x00, 0x00],
            &[0x7e, 0x00, 0x56, 0x00, 0x01, 0xff],
            &[0x7e, 0x00, 0x56, 0x00, 0x02, 0xff],
            &[0x7e, 0x00, 0x56, 0x00, 0x02, 0x00, 0x00, 0x00],
        ];
        for wire in malformed {
            assert!(dispatch.decode(wire).is_err(), "malformed vector must fail: {wire:02x?}");
        }
    }

}
