> **职责范围：** 本文是 Wire/Primitive/Sequence 切片的工程示例设计。规范语义由 [semantic-contracts.md](semantic-contracts.md) 唯一负责。本文提供具体表示、执行轨迹、Rust 映射和测试用例。不得引入冲突定义；发现差异时必须回到语义权威文档统一。

# Wire Primitive、Primitive 字段与 Sequence——工程设计

> **术语迁移：** 本工程示例沿用现有执行术语。与 ASN.1 对齐的 TypeExpr/Component/Presence/WirePlan 提案见 [semantic-contracts.zh-CN.md](semantic-contracts.zh-CN.md) 第 2.7 节。本文的 Primitive 表示线缆执行操作，不等于某一种 ASN.1 抽象类型。

**状态：** 工程设计提案；可开展专项评审，尚未冻结  
**日期：** 2026-12-28  
**适用范围：** 通用 Codec Core；先 NAS，PFCP 作为复用目标  
**参考证据：** 历史 Go Wire 实现和结绳 Rust 位操作 POC。Go 实现仅作为可选行为证据；本文独立定义目标合同。

## 1. 目的与范围

这是通用 Codec 设计的第一个具体纵向切片。本文将以下内容细化到足以实现和测试：
1. 规范内部 Bit 坐标；
2. NAS Schema Bit 坐标转换；
3. 有界读写操作；
4. 无符号固定宽度 Primitive 字段；
5. 连续 Sequence 执行和 Cursor 行为；
6. 原子失败和相邻位保持。

本文不声称变长 Region、条件、Placement、重复字段或完整 NAS 语法已经闭合。这些属于后续切片。

## 2. 坐标合同：两套坐标，一个内部表示

系统不得混淆协议/Schema 坐标与内部绝对 Bit offset。

### 2.1 当前 NAS Descriptor 合同中的 Schema 坐标

当前 NAS wire.go 对 Descriptor 坐标的说明：
- Octet 从 1 开始编号；
- Octet 内 Bit 编号也从 1 开始，1 表示最低有效位，8 表示最高有效位。

记作 `SchemaBitCoord(octet, bitNumberLSB)`。它不是 MSB-first Bit 索引。

### 2.2 规范内部坐标

通用 Runtime 使用：
- BitPos(0) = 第 0 个 Octet 的最高有效位；
- BitPos(1) = 向最低有效位方向的下一位；
- BitPos(8) = 第 1 个 Octet 的最高有效位。

转换：

`toBitPos(octet, bitNumberLSB) = (octet - 1) × 8 + (8 - bitNumberLSB)`

前置条件：
- octet >= 1；
- 1 <= bitNumberLSB <= 8；
- 减法、乘法和加法均使用 checked arithmetic。

示例：

| Schema 坐标 | 含义 | 内部 BitPos |
|---|---|---:|
| octet 1, bit 8 | 第一个/最高有效位 | 0 |
| octet 1, bit 1 | 最后一个/最低有效位 | 7 |
| octet 2, bit 8 | 第二个 Octet 的第一位 | 8 |
| octet 2, bit 1 | 第二个 Octet 的最后一位 | 15 |
| octet 3, bit 5 | LSB 编号下的第 5 位 | 19 |

该转换是边界适配器。Load 完成后，所有规范化 Plan offset 都是绝对 BitPos；执行阶段不得反复重新解释 Schema 坐标。

### 2.3 重要命名规则

不要把 Schema 的 bitNumberLSB 参数称为 msb。现有 Go 函数参数名为 msb，但其文档约定实际是 LSB 编号（1=LSB，8=MSB）。Rust 和规范化 Plan 应使用无歧义名称：
- `bit_number_lsb`：源 Descriptor 输入；
- `BitPos`：规范内部位置；
- `bit_order`：仅表示多位值的组装顺序。

该区分可以避免 off-by-seven 或字段位序反转错误。

## 3. Bit 提取与写入语义

### 3.1 Bit 序列

对字节切片 data，绝对 Bit 位置 p 对应：

```
octet_index = p / 8
bit_index_from_msb = p % 8
mask = 1 << (7 - bit_index_from_msb)
```

当且仅当 `data[octet_index] & mask != 0` 时，位置 p 的 Bit 为 1。

宽度为 w 的字段按线上顺序读取，字段最高有效位优先：

```
value = 0
for i in 0..w:
    value = (value << 1) | bitAt(data, p+i)
```

这定义字段内部的位序。多 Octet 整数的字节序仍是显式 Primitive 参数，不能从该位约定推断。

### 3.2 首个 Rust 切片支持的数值宽度

当前 Go Wire Primitive 和现有 Rust POC 都使用 uint64/u64 返回或存储数值 Bit 字段。因此首个数值 Primitive 合同为：

```
1 <= width <= 64
width < 64 时：value ∈ [0, 2^width - 1]
width = 64 时：value ∈ [0, 2^64 - 1]
```

宽度 0 在 Load 阶段作为无效数值字段定义拒绝。大于 64 的宽度不能静默截断，也不能走 u64 路径。若协议字段超过 64 位，本切片可将其表示为固定宽度字节序列，或未来单独增加宽整数 Primitive。

这是首个 Profile 的工程边界，不表示未来所有通用 Codec Profile 都只能使用 64 位数值。

### 3.3 Read 合同

输入：不可变字节、一个有界 Region、当前 Cursor、宽度。

前置条件：
- 1 <= width <= 64；
- Cursor 属于活动 Region；
- checked end = cursor.pos + width 成功；
- end <= region.end；
- region.end <= input.len() × 8，且乘法经过检查。

成功返回 `(value, cursorAt(end))`。失败返回类型化错误，并保持调用方 Cursor 不变。

实现必须先检查边界，再索引。截断字段不是值为零的字段。

### 3.4 Write 合同

输入：可变输出字节、有界 Region、起始位置、宽度和值。

前置条件：
- 与 Read 相同的宽度和 Region 检查；
- 值能由该宽度表示；
- 输出容量已经覆盖 Region；
- 活动写入所有权允许该 Bit 区间。

对每个字段 Bit，只设置或清除对应目标 mask。`[start,end)` 之外的所有 Bit 必须保持不变。

操作必须在修改输出前验证所有可能失败的前置条件。开始修改后，Bit 循环不得再包含可失败操作。因此拒绝的写入必须保持输出不变。

### 3.5 标量字节序与位序

适用时，Primitive 必须同时声明：
- BitOrder：连续线上 Bit 如何映射到字段有效位；
- ByteOrder：多 Octet 标量如何映射到数值有效位。

首个 NAS Bit 字段路径按上述规则 MSB-first 组装连续 Bit。对齐的多 Octet 无符号整数由 Profile 声明大端或其他明确字节序。字节序列本身没有整数端序。

不得通过反转 Bit 坐标约定来实现端序转换。

## 4. 具体示例：两个字段共享一个 Octet

输入 Octet：

`0xB2 = 1011_0010`

声明两个相邻字段：
- 字段 A：start = BitPos(0)，width = 3；
- 字段 B：start = BitPos(3)，width = 5。

Decode：
- A 读取 101₂ = 5；
- B 读取 10010₂ = 18；
- 两者位于同一个 Octet，但 Bit 区间不相交。

Mask：
- A 拥有 1110_0000（0xE0）；
- B 拥有 0001_1111（0x1F）；
- 0xE0 & 0x1F = 0，因此不存在重叠。

将 A=5、B=18 编码到初始为零的 Octet：
1. A 将 101 写入高 3 位：1010_0000（0xA0）；
2. B 将 10010 写入低 5 位：1011_0010（0xB2）。

由于 Mask 不相交，反向写入顺序也产生相同结果。

相邻位保持检查：
- 初始值为 0xFF；
- 只写 A=5；
- 结果必须为 1011_1111（0xBF），而不是 0xA0；
- 低 5 位不属于 A，因此必须保持为 1。

这是必需测试。它说明按 Byte 划分所有权过于粗糙：字段可以共享一个 Octet，同时拥有互不相交的 Bit。

### 4.1 重叠反例

若 A 拥有 [0,4)，B 拥有 [3,8)，且二者同时活动，则 Bit 3 被重复拥有。除非独立的共享 Bit 规则明确规定兼容所有权，否则 Load 必须拒绝该布局。Writer 不能按哪个字段最后执行来解决冲突。

## 5. Region 与 Cursor 合同

Region 是绝对 BitPos 上的左闭右开区间 [start,end)。有效 Region 满足：
- start <= end；
- Decode 时 end <= wire_bit_length；
- Encode 时 end <= 声明的输出 Bit 上限；
- 子 Region 被父 Region 包含。

Cursor 是 `(pos, active_region_id)`。有效条件为 region.start <= pos <= region.end。

成功读取 w 位后，pos 变为 pos+w。失败读取不改变 pos。在显式 BitPos 上成功执行的底层写入本身不推进语义 Cursor。地址由布局父节点提供：Sequence 提供当前 Cursor；Placement 提供静态验证过的定位 Region。Primitive 语义节点不携带独立绝对 offset。这样可以将底层 Wire 寻址与布局寻址分开。

Runtime 必须区分：
- **Cursor 消耗：** 下一个顺序子节点从前一个子节点终点开始；
- **定位访问：** 字段在声明的绝对或 Anchor 相对位置读写，不代表顺序消耗关系。

不能让一个 Cursor 同时表达这两个概念。

## 6. Sequence 合同

Sequence 是连续、有序组合，不是用于乱序或独立定位字段的通用容器。

给定子节点 c1..cn 和初始 Cursor p0：
- 子节点 ci 接收 c(i-1) 返回的 Cursor；
- 每个成功子节点返回 pi；
- p(i-1) <= pi <= region.end；
- 最终 Cursor 为 pn；
- Sequence 尾部策略决定 pn 必须等于 region.end、可以留下声明的 remainder，还是必须把 remainder 交给显式子节点。

不存在的条件子节点可以消耗 0 Bit，但其条件必须已经按 Presence 合同解析。这不允许无界且零进展的重复。

Sequence 子节点顺序就是线上语义顺序。每个子节点精确接收前驱返回的 Cursor。顺序 Primitive 从该 Cursor 开始，返回 cursor + width。Absent Presence 子节点返回相同 Cursor。若源描述字段具有独立固定 offset、存在 Gap 或执行顺序与线上顺序不同，Load 必须将其规范化为 Placement，不能强行放入 Sequence。Sequence 后父 Cursor 是最终子 Cursor，并受尾部策略约束：Exact 要求等于 region.end；任何允许的 remainder 都必须显式表示。

失败行为：
- 子节点错误会终止 Sequence；
- 不返回成功的部分消息；
- 公共 Encode API 不返回部分 Wire；
- Decode 不返回成功的部分 Value；
- 内部临时状态可以被修改，但失败返回前必须丢弃或回滚。

首个实现应使用分阶段输出缓冲区或 Writer checkpoint。不能为每个子节点复制整个输出。

## 7. Rust 实现合同

建议内部 API（名称仅示意）：

```rust
struct BitPos(usize);

struct Region {
    start: BitPos,
    end: BitPos,
}

struct Cursor {
    pos: BitPos,
    region: RegionId,
}

fn read_bits(
    input: &[u8],
    region: Region,
    cursor: Cursor,
    width: u8,
) -> Result<(u64, Cursor), DecodeError>;

fn write_bits(
    output: &mut [u8],
    region: Region,
    start: BitPos,
    width: u8,
    value: u64,
) -> Result<(), EncodeError>;
```

实现规则：
- start + width 使用 checked_add；
- input.len() × 8 使用 checked conversion 和 checked multiplication；
- 拒绝 1..=64 之外的宽度；
- width=64 时不能计算 `1u64 << 64`；
- width<64 时校验 value < `(1u64 << width)`；
- 修改前验证边界和所有权；
- 目标 Mask 使用 `1u8 << (7 - (absolute % 8))`；
- 长度/偏移转 usize 时使用 try_from；
- 位置和长度不能使用 wrapping arithmetic。

公共 API 不能只暴露无边界的 `read_bits_at(data, start, width)`。有界 Region 是操作合同的一部分。

## 8. NAS Go 参考：复用什么，不复用什么

当前 NAS Go wire.go 提供了有用参考行为：
- Schema 坐标为一基 Octet + LSB 编号 Bit 1..8；
- Runtime 将其转换为零基、MSB-first 绝对 Bit offset；
- Bit 读取按 MSB-first 组装字段值；
- Bit 写入逐个设置/清除 Mask，并保持相邻位；
- 对齐整数读取采用大端；
- Octet Reader 在推进前检查截断。

Rust 设计采用这些有用的外部语义，但强化合同：
- 坐标名称明确区分 LSB/MSB；
- 所有 offset/length 算术均带检查；
- 每个 Primitive 都受 Region 限制；
- 写入前校验宽度/值/边界；
- Load 拒绝零宽度数值字段；
- 首个数值宽度明确限制为 64 位；
- Sequence 与定位 Placement 访问是不同概念。

Go 行为不能作为协议正确性的证明。Go 实现存在歧义或缺少检查时，经协议评审后以本文合同为准。

## 9. 本切片必需测试矩阵

| ID | 输入/操作 | 预期结果 |
|---|---|---|
| WIRE-001 | 从 0x80 读取第一位 | 1 |
| WIRE-002 | 从 0x01 读取最后一位 | 1 |
| WIRE-003 | 从 0xB2 的 pos 0 读取 3 位 | 5 |
| WIRE-004 | 从 0xB2 的 pos 3 读取 5 位 | 18 |
| WIRE-005 | 将 A=5、B=18 写入零 Octet | 0xB2 |
| WIRE-006 | 将 A=5 写入 0xFF | 0xBF；低 5 位保持 |
| WIRE-007 | 反向顺序写入不相交 A/B | 仍为 0xB2 |
| WIRE-008 | 在最后一个有效 Bit 读取 width 1 | 成功 |
| WIRE-009 | 在最后一个有效 Bit 读取 width 2 | Truncated/OutOfRegion |
| WIRE-010 | width 0 | Load 拒绝 Descriptor/Primitive 拒绝无效宽度 |
| WIRE-011 | 数值 width 65 | UnsupportedWidth；不得截断 |
| WIRE-012 | width 64，值 u64::MAX | 成功 |
| WIRE-013 | width 3，值 8 | ValueOutOfRange；输出不变 |
| WIRE-014 | start+width 溢出 | ArithmeticOverflow；不索引 |
| WIRE-015 | Schema(octet=1, bitNumberLSB=1) | BitPos 7 |
| WIRE-016 | Schema(octet=2, bitNumberLSB=8) | BitPos 8 |
| WIRE-017 | 活动字段 [0,4) 与 [3,8) 重叠 | Load 拒绝 |
| WIRE-018 | Sequence 子节点超出父 Region | OutOfRegion；无成功结果 |
| WIRE-019 | Sequence 留下未声明尾随 Bit | TailPolicy 错误 |
| WIRE-020 | 值校验后写入失败 | 原输出不变 |

属性测试：
- 对每个 width 1..=64 和每个范围内值，`read(write(initial,p,width,value),p,width) == value`；
- 写入区间外的每个 Bit 均与初始值相同；
- 不相交写入可交换；
- 相邻写入组合结果等于一次整体写入；
- 任何越过 Region 的读写都必须拒绝；
- 成功 Sequence 的 Cursor 等于各子节点消耗宽度之和。

这些是已定义切片的实现测试，不代表完整 Codec 正确。

## 10. 退出条件与已知非目标

评审者确认以下内容后，本切片才可进入 Rust 实现：
- 源到内部坐标映射符合 NAS Descriptor 约定；
- BitOrder 与标量 ByteOrder 不混淆；
- 数值宽度边界明确；
- 读写均有 Region 边界和检查；
- 不相交 Bit 所有权保持相邻字段；
- Sequence 只用于连续 Cursor 组合；
- 定位访问不会混入 Sequence；
- 所列示例都有确定预期结果。

尚不包含：
- 有符号整数编码；
- 大于 64 位的宽数值字段；
- 变长字节串和长度前缀；
- 条件 Presence 和前向依赖；
- Repeat、Nested、Placement、Dispatch、OpaqueBytes、Delegate；
- 实际 DescriptorSet-to-Plan 编译；
- NAS 消息端到端适配器。

这些属于独立设计切片。支持构造器清单必须明确反映其缺失。

## 11. Root 输出覆盖与保留位策略

Bit Writer 保持相邻位是必要条件，但不足以定义完整编码消息。Root Encode 还必须定义声明输出范围内的每一个输出 Bit。

每个输出 Bit 必须且只能属于以下一种：
1. **FieldOwned：** 一个 Primitive/子节点是该位唯一写入者；
2. **ReservedConstant(value)：** Profile 声明固定值，通常为 0；
3. **CopyFromBaseWire：** 仅适用于未来明确接收兼容 base wire image 的 API；
4. **OpaquePreserved：** 有界 Opaque 值提供精确 Bit 序列；
5. **PermittedRemainder：** 外层 framing 合同明确允许该 Bit 位于编码消息范围之外。

任何 Bit 都不能静默未初始化、补零或从无关输入复制。没有 base wire 的全新 Encode 不支持 CopyFromBaseWire。Root Plan 在被接受用于 Encode 前，必须证明这些策略完整覆盖输出范围。

底层 write_bits Primitive 负责边界、值域和目标区间外 Bit 保持。Plan Executor 负责静态所有权/冲突检查和 Root 覆盖。除非性能分析证明必要，否则不要把 Plan 级所有权记账放入热点 Bit 循环。

## 12. 失败原子性与 Cursor 提交

底层 Reader 按值接收 Cursor，只在成功时返回新 Cursor。所有边界检查完成前，不修改共享 Cursor。

底层 Writer 在首次 Bit 修改前校验宽度、值域、Region 边界和输出容量。校验通过后，循环相对于已验证 Slice 范围不再失败。校验失败必须保持输出不变。

在 Sequence 层，只有子节点成功后才提交子状态。可行实现方式：
- 使用从父 Cursor 复制的子级局部 Cursor；
- 只暂存子值/结果，成功后提交返回 Cursor；
- 使用输出 Writer checkpoint（长度/Bit 位置），失败时截断/恢复；
- 若可变借用重叠导致 checkpoint 不安全，则写入有界子级暂存 Region。

不要为每个子节点复制整个累计输出缓冲区。公共 Encode 调用的整个输出在 Root 成功前都属于私有状态，因此返回 Err 并丢弃即可保证整条消息原子性。

## 13. 本切片的错误与边界分类

| 条件 | 阶段 | 错误 | 状态保证 |
|---|---|---|---|
| 源 octet < 1 或 bit number 不在 1..=8 | Load | InvalidDescriptorCoordinate | 不产生 Plan |
| 本切片数值 width=0 或 >64 | Load | UnsupportedWidth / InvalidFieldWidth | 不产生 Plan |
| 运行时值超出宽度 | Encode | ValueOutOfRange | 本次字段输出不变 |
| Cursor 位于活动 Region 外 | Decode/Encode | InvalidCursor | Cursor/输出不变 |
| 请求字段越过 Region 终点 | Decode | OutOfRegion 或 TruncatedInput | Cursor 不变 |
| 请求字段越过输入范围 | Decode | TruncatedInput | Cursor 不变 |
| 输出 Slice 未覆盖目标 Region | Encode | OutputTooSmall | 输出不变 |
| checked 位置/长度算术溢出 | Load 或执行 | ArithmeticOverflow | 不索引/分配/修改 |
| 两个活动 Plan 字段拥有同一 Bit，且无显式兼容规则 | Load | OverlappingOwnership | 不产生 Plan |
| Root 输出 Bit 没有声明所有者或填充/保留策略 | Load | IncompleteOutputCoverage | 不产生可编码 Plan |

Load 错误针对无效静态布局/Profile 元数据。Runtime 错误针对实际值、输入截断或输出容量。静态可确定的重叠或无效宽度不能拖到处理报文时才发现。

## 14. 具体 NAS Descriptor 映射检查点

本切片的源到 Runtime 映射：

| 源项目 | 规范化 Plan | Rust 表示 |
|---|---|---|
| 携带源 Octet/Bit 坐标的自定义选项 | Load 时检查并转换为绝对 BitPos | 已验证 BitPos |
| 声明宽度的数值 Protobuf 字段 | Primitive(FieldId, Unsigned(width), coordinate, bit order) | u64 值及宽度元数据 |
| 固定顺序且 Cursor 边界相邻的 V 字段 | Sequence(children, tail policy) | 不可变子 Plan 列表 |
| 共享 Octet 但 Bit 区间不同的固定字段 | Placement 或定位固定布局 Plan | 预验证绝对 Bit 区间 |
| 字节对齐的固定宽度字节字段 | Primitive(Bytes, fixed octet count) | 借用/拥有的字节 Slice |
| 未知线上影响选项 | Load 拒绝 | LoadError |

最后一行很重要：DescriptorPool 能暴露一个自定义选项，不代表系统理解了它。每个已识别选项值都必须映射到一个类型化 Plan 参数；未知值 fail closed。

具体自定义选项名称和坐标字段必须在设计 Loader 切片时从固定 NAS DescriptorSet/Schema 合同中读取。不得从本文的通用表格猜测这些名称。

## 15. 参考实现审计：复用行为，强化合同

已检查当前 NAS Go wire.go 和结绳 Rust POC。它们提供有用行为，但都不直接作为完整合同。

| 参考实现观察 | 评估 | 结绳必须满足的合同 |
|---|---|---|
| Go 将一基 Octet + LSB Bit 坐标转换为零基 MSB-first 绝对位置 | 复用映射 | 源坐标和规范坐标使用不同名称/类型；Load 只转换一次 |
| Go readBitsAt 按 MSB-first 组装 | 当前 NAS Profile 可复用 | 独立定义并用 0xB2 测试 |
| Go writeBitsAt 逐个设置/清除 Mask | 复用 Bit 行为 | 修改前显式校验宽度/值/边界 |
| Go readUint 读取 1..8 Octet 大端整数 | 仅复用当前对齐整数行为 | ByteOrder 显式声明；宽度/值域检查 |
| Go readBitsAt 对 width=0 返回 0 | 不继承 | Load 拒绝零宽度数值字段 |
| Go readBitsAt 使用 uint64，但该 Helper 不强制 width<=64 | 不继承 | 首个数值 Profile 显式拒绝 >64；未来宽值另设表示 |
| Go writeBitsAt 假设调用方提供足够大缓冲区且无错误返回 | 不作为公共 Primitive | Rust Write API 校验 Region/输出容量并返回类型化错误 |
| Go bitCapacity 和 start+width 算术未检查 | 不继承 | 边界检查前使用 checked 乘法/加法 |
| Rust POC 已拒绝 >64 宽度并对 start+width 使用 checked_add | 复用方向 | 还需 checked_mul 计算字节到 Bit 容量，并增加 Region 检查 |
| Rust POC 使用 data.len()*8，未检查乘法 | 强化 | checked_mul(8)，溢出返回 ArithmeticOverflow |
| Rust POC write_bits 不检查 value 是否符合 width | 使用前修正 | width=3、value=8 必须返回 ValueOutOfRange 且输出不变 |
| Rust POC 将 width=0 作为 no-op 接受 | 不继承 | 拒绝 width=0 |
| Rust POC 检查整个 Slice，但不检查父 Region | 强化 | 每次操作都接收/派生活动 Region，不能越界 |

### 15.1 必须避免的实现缺陷：值静默截断

width=3 时，无符号合法值只有 0..=7。若调用方传入 8（二进制 1000），只写低三位的循环会输出 000，静默丢失高位。

正确行为：

```
write_bits(output, region, start, width=3, value=8)
  -> Err(ValueOutOfRange)
  -> output unchanged
```

该检查独立于输出边界检查。两者必须在任何修改前都通过。

### 15.2 现有 Rust POC 成为参考测试工具前必须完成的修正

以下是 POC 级修正，不是生产 Codec 实现。它们已在 src/lib.rs 的提交 9d1aceb 中应用。实现增加 BitRegion 有界读写 Helper 和以下测试：
1. 读/写拒绝 width=0；
2. 写入拒绝过宽值；
3. 字节长度到 Bit 长度的乘法检查；
4. 父 Region 边界检查；
5. 写失败保持原输出；
6. 不相交 Bit 写入可交换并保持相邻位。

已有 Masked Round-trip 工作负载仍可用于吞吐测量，但直接负向测试才能检测值静默截断。扩展测试已提交；精确 HEAD 的 Actions 执行仍待完成。

## 16. 本切片评审结论

本切片的逻辑模型已足以指导实现。POC 源码修正已提交，但尚未由 CI 验证。首先对当前 PR HEAD 获取 Actions 运行，确认扩展测试确实执行。然后增加一个仅使用有界 Region Primitive 的小型 Sequence Executor。之后才设计下一切片：变长有界 Region。此前的成功 Actions 运行早于源码修正，不能作为本次修正的证据。

## 17. Primitive 寻址统一

底层 Wire API 有意采用位置寻址：read_bits/write_bits 接收绝对 BitPos 或有界 Region。语义 Primitive 不独立定位。

- 在 Sequence 下，父节点将当前 Cursor 传给 Primitive 作为起点；子节点返回精确终点 Cursor。
- 在 Placement 下，父节点传入 Segment 已验证的绝对起点和 Region；仅仅因为在该位置读/写，不会推进 Sequence Cursor。
- 因此同一个 Primitive 值 Codec 可以在两种上下文复用，而不必在 PrimitiveSpec 中嵌入第二个可能冲突的 offset。

该规则与 semantic-contracts.md §§3.3、4.2、4.3 同步。

## 18. Sequence 具体执行合同

本节将 Sequence Cursor 行为具体化，避免与 Placement 混淆。

### 18.1 最小 Plan 形状

顺序 Plan 包含：
- 一个父 Region；
- 有序子 Plan 列表；
- 一个终止策略；
- 不含子节点自有绝对起始 offset。

子节点接收前驱返回的 Cursor。宽度为 w 的固定 Primitive 从输入 Cursor 开始，成功终点为输入 Cursor+w。条件已解析为 No 的 Presence 子节点返回相同 Cursor。定位字段不是直接顺序子节点；它通过 Placement 和自身已验证 Segment Region 执行。

### 18.2 成功示例：同一 Octet 的两个字段

输入：0xB2（10110010）。父 Region：[0,8)。Plan：

```
Sequence(
  Primitive(A, Unsigned(3)),
  Primitive(B, Unsigned(5)),
  ExactEnd
)
```

Decode 转换：

| 步骤 | 子节点 | 输入 Cursor | 读取 Bit | 值 | 返回 Cursor |
|---|---|---:|---|---:|---:|
| 0 | Sequence 开始 | 0 | — | — | 0 |
| 1 | A | 0 | 101 | 5 | 3 |
| 2 | B | 3 | 10010 | 18 | 8 |
| 3 | ExactEnd | 8 | — | — | 在 8 成功 |

结果包含 A=5、B=18；消耗终点精确为 8。没有子节点保存起始 offset。底层 Bit Reader 使用 Sequence 提供的 Cursor。

Encode 使用相同 Cursor 起点和写入所有权：
- A 写入 [0,3)；
- B 写入 [3,8)；
- 区间不相交；
- 最终输出为 0xB2；
- 只有 Plan 声明的消息范围被覆盖时 ExactEnd 才成功。

### 18.3 成功示例：不存在的子节点消耗 0

父 Region：[0,4)。Plan：

```
Sequence(
  Primitive(A, Unsigned(3)),
  Presence(condition = No, child = Primitive(B, Unsigned(5))),
  Primitive(C, Unsigned(1)),
  ExactEnd
)
```

若 A 读取 101，Cursor 变为 3。Presence(No) 返回 Absent，Cursor 仍为 3。因此 C 读取 Bit 位置 3，返回 Cursor 4。不能因为不存在子节点的最大宽度为 5，就跳过 5 位。

该示例仅在决定 No 的条件已由声明的前置字段或调用事实提供时有效。若条件为 Unknown，Sequence 在 Presence 节点失败，不得猜测 No。

### 18.4 失败与父级提交

父 Region：[0,7)。使用同样的 A(3) 后 B(5) Plan：
- A 局部成功，返回 Cursor 3；
- B 需要 [3,8)，超过父 Region；
- B 返回 OutOfRegion/TruncatedInput；
- Sequence 返回失败，不返回成功的部分值，也不返回 Cursor 3；
- 父节点只看到失败。

Encode 时，Root 输出缓冲区属于本次调用私有状态。任何后代失败，Encode 都返回 Err 并丢弃未暴露输出。调用方无法观察部分 Wire。只有实现打算捕获子错误并继续时才需要内部 checkpoint，而本 Sequence 合同不允许这样做。

### 18.5 终止策略

Sequence 终止策略只能是：
- ExactEnd：最终 Cursor 必须等于 parent.end；
- ReturnRemainder：将精确未消费 Region 返回父节点；仅当父节点声明如何消费/保留时合法；
- ExplicitRemainder(child)：在 [finalCursor,parent.end) 上执行声明的 remainder 子节点，并要求它满足自身精确边界合同。

Root 上不能静默接受 ReturnRemainder：公共消息/framing API 必须显式暴露 remainder，或按 Root framing 合同拒绝。

### 18.6 面向 Rust 的执行接口

示意内部接口：

```rust
struct SequencePlan {
    children: Vec<PlanNode>,
    tail: SequenceTailPolicy,
}

struct DecodeOutcome {
    value: NodeValue,
    end: BitPos,
    retained: RetainedData,
}

fn decode_sequence(
    plan: &SequencePlan,
    state: &mut DecodeState,
    parent: Region,
    start: BitPos,
) -> Result<DecodeOutcome, DecodeError>;
```

实现应使用子级局部 Cursor/ValueEnv 执行，只有成功时才发布返回终点和值。若更大的调用失败，整个每次调用结果都被丢弃。对应 Encode 路径采用相同的父级寻址规则和私有 Root Writer。

该接口仅作示意；具体 Rust 生命周期和所有权在实现时选择。本切片语义合同具有规范性。

### 18.7 额外 Sequence 验收测试

| ID | 场景 | 预期 |
|---|---|---|
| SEQ-001 | [0,8) 中先 3-bit A，再 5-bit B | 起点 0、3；终点 8 |
| SEQ-002 | A 与 C 之间有 Presence(No) | 不存在子节点消耗 0；C 从 A 终点开始 |
| SEQ-003 | Presence(Unknown) | 失败；不得视为 Absent |
| SEQ-004 | 第二个子节点越过父 Region | Sequence 失败；不产生成功的部分结果 |
| SEQ-005 | ExactEnd，但最终 Cursor 早于 parent.end | TailPolicy 错误 |
| SEQ-006 | ReturnRemainder | 精确 remainder 返回父节点，绝不静默丢弃 |
| SEQ-007 | ExplicitRemainder 子节点精确消费 remainder | 在 parent.end 成功 |
| SEQ-008 | 定位子节点直接出现在 Sequence 中 | Load 拒绝或规范化到 Placement |
| SEQ-009 | Encode 子节点失败 | 不产生公共部分输出 |
| SEQ-010 | 兄弟 Bit 写入不相交 | 结果与顺序无关，未拥有 Bit 保持不变 |
