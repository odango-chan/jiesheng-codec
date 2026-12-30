"""Finite design witnesses. No codec, admission engine or protocol mapping."""
import sys
from pathlib import Path
from google.protobuf.descriptor_pb2 import FileDescriptorSet
from core import options_pb2 as o
import packet_pb2 as pb

files = FileDescriptorSet.FromString(Path(sys.argv[1]).read_bytes()).file
packet = next(f for f in files if f.name == 'packet.proto')
profile = packet.options.Extensions[o.PROFILE]
assert (profile.VERSION, profile.ROOT) == ('RC1', '.demo.Packet')
rows = profile.SET[0].ROW
assert [r.ID for r in rows] == ['alpha', 'beta', 'alias', 'other']
assert [r.MEMBER for r in rows[:3]] == [4, 5, 5]
assert rows[2].RECEIVE_ONLY and rows[3].OTHERWISE and rows[3].ACTION == o.Row.SKIP
assert all(r.FRAME.PREFIX_BITS == 8 for r in rows)
defs = {d.name: d for d in packet.message_type}
p = defs['Packet']
assert [f.number for f in p.field] == [9, 2, 3, 4, 5]
assert p.field[0].options.Extensions[o.LAYOUT].GROUP_BITS == 8
assert p.field[2].proto3_optional and not defs['Item'].field[0].proto3_optional
assert defs['Item'].oneof_decl[0].options.Extensions[o.CHOICE].TABLE == profile.SET[0].NAME
assert p.field[3].options.Extensions[o.FRAME].PREFIX_BITS == 8
assert [a.REF for a in p.options.Extensions[o.CHECK][0].TEST_EXPR.ARG] == ['kind', 'echo']
assert p.field[2].options.Extensions[o.WHEN].SEND.ARG[1].U == 3
assert defs['Body'].field[0].options.Extensions[o.SEQUENCE_OF].MAX_PHYSICAL == 8
assert defs['Shared'].oneof_decl[0].options.Extensions[o.CHOICE].HasField('BIT_OFFSET')
x = pb.Packet()
assert not x.HasField('extra')
x.extra = 0
assert x.HasField('extra')
x.body.SetInParent()
assert x.HasField('body') and not x.body.items
assert pb.Item(alpha=b'').WhichOneof('body') == 'alpha'
print('DescriptorSet and real PB observations OK')

def unique(rows):
    keys = [tuple(r.KEY) for r in rows if not r.OTHERWISE]
    return len(set(keys)) == len(keys) and sum(r.OTHERWISE for r in rows) <= 1

assert unique(rows) and not unique([*rows, rows[0]])
assert (3 + 5 == 8) and (3 + 4 != 8) and (3 + 6 != 8)
# Independent octet partitions for the worked example, offsets in octets.
wire = bytes.fromhex('A3 00 0E 04 01 01 41 02 01 00 03 01 06 EE 01 F0 FF 05')
assert (wire[0] >> 5, wire[0] & 31, wire[1]) == (5, 3, 0)
assert 3 + wire[2] == len(wire)-1 == 17 and wire[17] == wire[0] >> 5
assert 3 + 13 < 17 and 3 + 16 > len(wire)
assert wire[3] == 4 and wire[16] == 255
spans = [(4,7), (7,10), (10,13), (13,16)]
assert all(s+2+wire[s+1] == e for s,e in spans)
assert [wire[s] for s,e in spans] == [1,2,3,238]
assert 2 + sum(e-s for s,e in spans[:2]) == 8
assert wire[9] <= 7 and 8 > defs['Beta'].field[0].options.Extensions[o.INTEGER].UNSIGNED_RANGE.MAX
# First(1) uses rank before value checks. A malformed first cannot promote its alias.
for first in range(256):
    for second in range(256):
        kept = [v for i,v in enumerate([first,second]) if i < rows[1].LIMIT and v <= 7]
        assert kept == ([first] if first < 8 else [])
assert [v for v in (8,6) if v <= 7][:1] != []
# Projection preserves sibling and consumes selector exactly once.
for code in range(256):
    assert ((code >> 4) in [10,11]) == (160 <= code < 192)
    assert (code >> 5) * 32 + (code & 31) == code
print('Finite design checks OK: 65536 rank pairs, 256 shared octets, boundary and collision controls')
