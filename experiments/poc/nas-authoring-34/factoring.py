"""PR #68, read-only comparison of field occurrences, reuse and QoS constraints.

Inputs come from fragments.py after the pre-repair and candidate descriptors
have passed their own checks. Outputs are audit evidence, never Schema inputs.
"""
from collections import Counter
from functools import lru_cache
from itertools import combinations, product
import csv
import json

import nas_rc1_pb2 as nas


def save(dest, name, rows):
    with (dest/(name+'.csv')).open('w', newline='') as stream:
        w = csv.DictWriter(stream, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


def child(field):
    return field.type_name.split('.')[-1]


def options(field):
    for ext in (nas.COMPONENT, nas.C, nas.M, nas.O):
        if field.options.HasExtension(ext):
            return field.options.Extensions[ext]
    return nas.Component()


def costs(types):
    @lru_cache(None)
    def weight(name):
        if name not in types:
            return 0
        return sum(1 + weight(child(f)) for f in types[name].field)
    return weight


def paths(dest, old, new, entries):
    # Two different evaluation orders separate the interaction between a
    # changed fan-out and a new edge into the same subtree.
    union = {**old, **new}
    vlan = 'ExtendedVlanPcpDeiComponent'
    qos = 'QosRule'
    sor = 'SorGeographicalAreaDescription'
    first = costs(old)
    last = costs(new)
    stage1 = costs({**old, vlan: new[vlan]})
    stage2 = costs({**union, **old, vlan: new[vlan], qos: new[qos]})
    stage3 = costs({**union, sor: old[sor]})
    reverse1 = costs({**union, sor: old[sor], vlan: old[vlan], qos: old[qos]})
    reverse2 = costs({**union, sor: old[sor], vlan: old[vlan]})
    assert (first(qos), stage1(qos), last(qos), reverse2(qos)) == (100, 96, 294, 306)
    assert (first('PacketFilter'), last('PacketFilter')) == (87, 83)
    assert (first('ExtendedProtocolConfigurationOptions'),
            last('UplinkExtendedProtocolConfigurationOptions'),
            last('DownlinkExtendedProtocolConfigurationOptions')) == (39, 42, 368)
    assert (last('RequestedQosRules'), last('RequestedQosFlowDescriptions')) == (295, 28)
    rows = []
    reused = Counter()
    impact = Counter()
    for entry in sorted(entries):
        weights = [fn(entry) for fn in (first, stage1, stage2, stage3, last)]
        rev = [fn(entry) for fn in (first, reverse1, reverse2, stage3, last)]
        assert weights[-1] == entries[entry][0]
        contributions = dict(zip(('vlan', 'qos', 'epco', 'sor'), [b-a for a, b in zip(weights, weights[1:])]))
        contributions.update(dict(zip(('epco_first', 'qos_second', 'vlan_third'),
                                      [b-a for a, b in zip(rev[:3], rev[1:])])))
        # Independent propagation of incoming reference multiplicities.
        def calls(name):
            if name in new:
                reused[name] += 1
                for f in new[name].field:
                    calls(child(f))
        calls(entry)
        impact.update(contributions)
        rows.append(dict(entry=entry, before=weights[0], after=weights[-1],
                         delta=weights[-1]-weights[0], **contributions))
    assert sum(r['before'] for r in rows) == 5955
    assert sum(r['after'] for r in rows) == sum(len(new[k].field)*n for k, n in reused.items()) == 9238
    assert (reused[qos], reused['PacketFilter'], reused[vlan], reused[sor]) == (11, 34, 68, 4)
    assert [impact[k] for k in ('vlan','qos','epco','sor')] == [-16, 594, 2653, 52]
    assert [impact[k] for k in ('epco_first','qos_second','vlan_third')] == [1101, 2266, -136]
    save(dest, 'path-attribution', rows)
    save(dest, 'fanout', [dict(owner=k, visits=n, own_fields=len(new[k].field),
                               field_paths=n*len(new[k].field), subtree=last(k))
                          for k,n in sorted(reused.items())])
    print('Attribution', dict(impact), 'entry deltas', dict(Counter(r['delta'] for r in rows)))
    return dict(impact)


def components(dest, old, new):
    def sites(types):
        return {(name, f.name): options(f) for name,m in types.items()
                for f in m.field if f.options.HasExtension(nas.COMPONENT)}

    a, b = sites(old), sites(new)
    added, removed = b.keys()-a.keys(), a.keys()-b.keys()
    edited = {k for k in a.keys() & b.keys() if a[k] != b[k]}
    assert (len(a), len(b), len(added), len(removed)) == (515, 553, 46, 8)
    def family(name):
        if name.startswith('Sor'):
            return 'SOR'
        return 'QoS' if name.startswith('Qos') else 'ePCO'

    def arguments(p):
        return {f.name: value for f, value in p.ListFields()} if p is not None else {}

    turnover = [sum(len(arguments(side[k])) for k in keys)
                for side, keys in ((b, added),(a, removed),(b, edited),(a, edited))]
    print('Projected COMPONENT attribute counts, added/retired/retained after/before', turnover)
    ledger = []
    counts = Counter()
    for key in sorted(added | removed | edited):
        name, field = key
        state = 'added' if key in added else 'removed' if key in removed else 'edited'
        counts[family(name), state] += 1
        p = b.get(key)
        trials = []
        if key in added:
            if p.HasField('discriminator'):
                trials.append('same sibling per choice; retain arm code')
            if p.count_source_field:
                trials.append('needs proof of element count rather than length')
            if p.HasField('iei'):
                trials.append('same tag width within group; retain tag and format')
            if p.HasField('value_min_octets') and p.value_min_octets == p.value_max_octets:
                trials.append('fixed SIZE; retain exact size')
            if p.bit_width and (p.HasField('value_min') or p.HasField('value_max')):
                trials.append('compare with unsigned width domain')
        ledger.append(dict(owner=name, field=field, family=family(name), state=state,
                           before=json.dumps(arguments(a.get(key)), sort_keys=True),
                           after=json.dumps(arguments(p), sort_keys=True),
                           candidate=' | '.join(trials) or 'no blanket removal'))
    save(dest, 'component-delta', ledger)
    print('Component turnover', dict(counts), 'edited', sorted(edited))

    # Test a numeric-domain projection, not descriptor equality. In particular
    # an explicit maximum of zero must survive (delete and no-filter change).
    dropped = Counter()
    tests = 0
    for k in added:
        p = b[k]
        if not p.bit_width or not p.HasField('value_min') or not p.HasField('value_max'):
            continue
        cap = (1 << p.bit_width) - 1
        reduced = arguments(p)
        for key, default in [('value_min', 0), ('value_max', cap)]:
            if reduced[key] == default:
                del reduced[key]
                dropped[family(k[0])] += 1
        for x in range(-1, cap+2):
            assert (p.value_min <= x <= p.value_max) == (
                reduced.get('value_min', 0) <= x <= reduced.get('value_max', cap))
            tests += 1
    assert sum(dropped.values()) == 11
    groups = Counter()
    for owner, m in new.items():
        for idx in range(len(m.oneof_decl)):
            arms = [f for f in m.field if f.HasField('oneof_index') and f.oneof_index == idx]
            parts = [b[owner,f.name] for f in arms if (owner,f.name) in added]
            if not parts:
                continue
            if all(p.HasField('discriminator') for p in parts):
                assert len(parts) == len(arms)
                assert len({p.discriminator for p in parts}) == len(parts)
                assert len({(p.discriminator_source_kind,p.discriminator_source_field) for p in parts}) == 1
                assert parts[0].discriminator_source_kind == nas.SIBLING
                assert parts[0].discriminator_source_field in {f.name for f in m.field}
                groups['selector_args'] += 2*(len(parts)-1)
            elif all(p.HasField('iei') for p in parts):
                assert {p.iei_width_bits for p in parts} == {16}
                groups['width_args'] += len(parts)-1
            else:
                raise AssertionError(owner)
    fixed = sum(b[k].HasField('value_min_octets') and b[k].value_min_octets == b[k].value_max_octets
                for k in added)
    assert groups == {'selector_args': 30, 'width_args': 9} and fixed == 12
    adj = []
    for owner, m in new.items():
        for prev, f in zip(m.field, m.field[1:]):
            if f.label == f.LABEL_REPEATED and options(prev).value_source == 'derived':
                adj.append(dict(owner=owner, predecessor=prev.name, repeated=f.name,
                                bits=options(prev).bit_width, bound=options(f).count_source_field == prev.name,
                                added=(owner, f.name) in added))
    save(dest, 'adjacency', adj)
    assert sum(r['added'] and r['bound'] for r in adj) == 5
    assert len(adj) == 47 and sum(r['bound'] for r in adj) == 31
    assert all(r['bound'] for r in adj if r['bits']==4)
    assert any(r['owner']=='PacketFilter' and not r['bound'] for r in adj)
    print('Parameter trials', dict(dropped), tests, dict(groups), fixed, 'adjacent/bound',
          len(adj), sum(r['bound'] for r in adj), '4-bit', sum(r['bits']==4 for r in adj))
    return dict(attributes=turnover, gross=len(added), retired=len(removed), edited=len(edited), width_bounds=dict(dropped),
                size_pairs=fixed, adjacency=len(adj), links=sum(r['bound'] for r in adj), **groups)

def contracts(dest, types):
    # Finite domains of list kind, count and local tail size. A missing
    # list is distinct from a full-list arm with zero elements.
    domains = {}
    for f in types['QosRule'].field:
        if not f.HasField('oneof_index'):
            continue
        code = options(f).discriminator
        fields = types[child(f)].field
        limit = options(fields[0])
        lists = [child(x) for x in fields if x.label == x.LABEL_REPEATED]
        kind = lists[0] if lists else 'none'
        tail = [0, 1, 2] if any(child(x)=='QosModificationTail' for x in fields) else (
            [2] if any(child(x)=='QosFlowBinding' for x in fields) else [0])
        domains[code] = set(product([kind], range(limit.value_min, limit.value_max+1), tail))
    assert set(domains) == set(range(1, 7))
    assert sum(map(len, domains.values())) == 158
    pairs = []
    for i, j in combinations(sorted(domains), 2):
        witness = sorted(domains[i] ^ domains[j])[0]
        pairs.append(dict(left=i, right=j, kind=witness[0], count=witness[1], tail=witness[2],
                          accepted_by=i if witness in domains[i] else j))
    save(dest, 'distinct-operations', pairs)

    # Ignore the operation after grouping. Give each operation the tightest
    # common super-domain. Report every tuple newly admitted by this erasure.
    plans = {'six': [(i,) for i in range(1,7)], 'four': [(1,4),(3,),(5,),(2,6)],
             'three': [(1,3,4),(5,),(2,6)]}
    extra = []
    results = {}
    size = costs(types)
    for label, groups in plans.items():
        for group in groups:
            shared = set.union(*(domains[k] for k in group))
            for code in group:
                for k, n, t in sorted(shared-domains[code]):
                    extra.append(dict(plan=label, code=code, kind=k, count=n, tail=t))
        # Projected groups keep one explicit arm + count per group, a
        # repeated slot per nonempty list type and one shared optional tail.
        weight = 4 + 2*len(groups) + 1 + size('QosModificationTail')
        for group in groups:
            kinds = {k for i in group for k, _, _ in domains[i]}
            assert len(kinds) == 1
            kind, = kinds
            if kind != 'none':
                weight += 1+size(kind)
        if label == 'six':
            weight = size('QosRule')  # actual existing arm-local tails
        results[label] = dict(local_paths=weight, paths=9238-11*(size('QosRule')-weight),
                              extra=sum(r['plan']==label for r in extra))
    assert [p['extra'] for p in results.values()] == [0,34,37]
    save(dest, 'erased-guards', extra)
    print('Erasure experiments', results, 'pairs', len(pairs), flush=True)
    return results


def grouped(wire):
    """Independent inverse for the three list shapes on the finite fixture alphabet."""
    end = 3 + int.from_bytes(wire[1:3], 'big')
    if end < 4 or end > len(wire):
        return None
    op, dqr, n = wire[3] >> 5, wire[3] >> 4 & 1, wire[3] & 15
    # Only list interpretation is shared. The obligations remain independent.
    if op not in range(1,7) or (op in (2,6) and n) or (op in (3,5) and not n):
        return None
    stride = 0 if op in (2,6) else 1 if op == 5 else 3
    left = 4 + n * stride
    permitted = (2,) if op == 1 else (0,) if op == 2 else (0,1,2)
    if end-left not in permitted:
        return None
    items = [wire[4+i*stride:4+(i+1)*stride] for i in range(n)]
    if stride == 3:
        assert all(item[0] >> 4 == 3 and item[1:] == bytes([1,1]) for item in items)
    ids = [item[0] & 15 for item in items]
    return (wire[0], op, dqr, ids, wire[left:end]), wire[end:]


def pack_grouped(values):
    rule, op, dqr, ids, tail = values
    data = bytes(ids) if op == 5 else b''.join(bytes([48+i,1,1]) for i in ids)
    size = 1 + len(data) + len(tail)
    return bytes([rule, size//256, size%256, op*32+16*dqr+len(ids)])+data+tail


def differential(parse, emit):
    # Independent factored interpretation of TS 24.501 table 9.11.4.13.1.
    # Compare the current six-arm PB probes with one shared list per kind
    # and a retained operation key. Vary DQR, IDs, zero and nonzero QFI.
    tests = Counter()
    successor = bytes.fromhex('01 00 01 40')
    for op, n, tail, dqr, ul in product(range(1,7), range(16), range(4), range(2), (False,True)):
        permitted_count = n == 0 if op in (2,6) else n >= 1 if op in (3,5) else True
        permitted_tail = tail == 2 if op == 1 else tail == 0 if op == 2 else tail <= 2
        # Rotate identifiers, including the high end of the 4-bit domain.
        ids = [(15-i) & 15 for i in range(n)]
        sequence = bytes(ids) if op == 5 else b''.join(bytes([48+i,1,1]) for i in ids)
        trailer = bytes([0 if dqr else 255, (64 if dqr else 0) if ul else 63, 0])[:tail]
        payload = bytes([(op<<5) | (dqr<<4) | n])+sequence+trailer
        wire = bytes([23])+len(payload).to_bytes(2,'big')+payload
        reduced = grouped(wire+successor)
        assert (reduced is not None) == (permitted_count and permitted_tail)
        try:
            obj, rest = parse(wire+successor, ul)
        except ValueError:
            assert not (permitted_count and permitted_tail)
            tests['rejected'] += 1
            continue
        assert permitted_count and permitted_tail and rest == successor
        arm = obj.WhichOneof('operation')
        body = getattr(obj, arm)
        assert obj.DESCRIPTOR.fields_by_name[arm].GetOptions().Extensions[nas.COMPONENT].discriminator == op
        assert obj.qos_rule_identifier.value == 23 and obj.dqr.value == bool(dqr)
        assert (hasattr(body,'identifiers'), hasattr(body,'filters')) == (op == 5, op in (1,3,4))
        if n:
            elements = body.identifiers if op == 5 else body.filters
            assert [f.identifier.value for f in elements] == ids
        holder = body.tail if hasattr(body,'tail') else body
        if tail:
            assert holder.precedence.value == trailer[0] and holder.HasField('flow') == (tail == 2)
        if tail == 2:
            assert holder.flow.qos_flow_identifier == trailer[1] & 63
            assert holder.flow.HasField('segregation') == ul
        values, unread = reduced
        assert values == (23, op, dqr, ids, trailer) and unread == rest
        assert emit(obj, ul) == pack_grouped(values) == wire
        tests['preserved'] += 1
        # First rule ends INSIDE a required element, although another
        # valid rule starts immediately afterwards. It cannot supply bytes.
        if n:
            cut = 1 + len(sequence)-1
            shortened = wire[:1]+cut.to_bytes(2,'big')+payload[:cut]
            assert grouped(shortened+successor) is None
            try:
                parse(shortened+successor, ul)
            except ValueError:
                tests['local_cuts'] += 1
            else:
                raise AssertionError('read across rule boundary')
    assert (tests['preserved'], tests['rejected'], tests['local_cuts']) == (632, 904, 600)
    print('Factored comparison', dict(tests))
    return tests


def audit(dest, before, types, entries, parse, emit):
    results = dict(attribution=paths(dest,before,types,entries), parameters=components(dest,before,types),
                   shapes=contracts(dest,types), probes=differential(parse,emit),
                   scope='structural and bounded differential, no alternate Schema or runtime')
    (dest/'factoring.json').write_text(json.dumps(results, indent=2, sort_keys=True))
