
// Migration experiment, not an allocation of production extension numbers.
extend google.protobuf.MessageOptions {
  optional string DEFAULT_BIND = 58009;
  optional Slot.Source DEFAULT_SOURCE = 58010;
  optional Slot.Multiplicity PREFIX_REPETITION = 58011;
}
extend google.protobuf.FieldOptions {
  optional string BIND = 58012;
  optional Slot.Source SOURCE = 58013;
  optional uint32 MIN_ITEMS = 58014;
  optional bool LOCAL_COUNTER = 58015;
  optional uint32 ORDER = 58016;
  optional string LAYOUT = 58017;
  optional bool DECODE_ONLY = 58018;
  optional uint32 VALUE_BITS = 58019;
}
