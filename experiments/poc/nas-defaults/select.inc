message Selection {
  optional string selector = 1;
  optional nascodec.v1.NasDiscriminatorSourceKind origin = 2;
  optional string ancestor = 3;
  optional nascodec.v1.NasDiscriminatorKind code_kind = 4;
  optional bool guarded = 5;
  optional uint32 otherwise = 6;
}
extend google.protobuf.OneofOptions {
  optional Selection SELECT = 58007;
}
extend google.protobuf.FieldOptions {
  optional uint32 CASE = 58008;
}
