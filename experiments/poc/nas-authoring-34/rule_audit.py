"""PR 68, review only. No rewritten schema, runtime plan or profile inputs.

Regenerate deltas against the archived ledgers. Inference reads the current
business declarations without the layout payload. The latter is an oracle
only. Suppressing a local sequence does not erase entry or support contracts.
"""
from collections import Counter, defaultdict
import csv
import json
from pathlib import Path
import re
import sys

root = Path(sys.argv[1])
sys.path.insert(0, str(root/'draft/gen'))
from google.protobuf import text_format
from google.protobuf.descriptor_pb2 import FileDescriptorSet
import nas_rc1_pb2 as nas

archive = Path('docs/archive/through-m')
report = root/'rule-audit'
report.mkdir(exist_ok=True)


def table(name):
    with (archive/(name+'-v8.csv')).open(newline='') as f:
        return {x['rule_id']: x for x in csv.DictReader(f)}


def save(name, rows):
    with (report/(name+'.csv')).open('w', newline='') as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


def snapshot(mode):
    files = FileDescriptorSet.FromString((root/mode/'gen/all.pb').read_bytes()).file
    modules = [f for f in files if f.options.HasExtension(nas.MODULE)]
    rules = [r for f in modules for r in f.options.Extensions[nas.MODULE].rules]
    assert len(rules) == 833
    return ({r.id: r for r in rules}, {f.package+'.'+m.name: m for f in modules for m in f.message_type})


def opt(f):
    for k in (nas.COMPONENT, nas.M, nas.C, nas.O):
        if f.options.HasExtension(k):
            return f.options.Extensions[k]
    return nas.Component()


def slot(x):
    return x.message, x.field


def kind(s):
    return nas.NasLayoutStepKind.Name(s.kind).removeprefix('NAS_LAYOUT_STEP_KIND_')


def flatten(seq):
    for s in seq:
        yield s
        yield from flatten(s.steps)


def symbol(m, k):
    return m.DESCRIPTOR.fields_by_name[k].enum_type.values_by_number[getattr(m, k)].name


def identity(m):
    # Prose, notes and spec links are excluded only for this comparison.
    def payload(d):
        for f, v in d.ListFields():
            if f.name in {'note', 'notes', 'spec_ref', 'summary', 'readiness_note', 'context_description'}:
                continue
            items = v if f.is_repeated else [v]
            yield f.name, tuple(identity(x) if f.message_type else x for x in items)
    return tuple(payload(m))


past = table('registry-asn1')
early = table('element-layout')
counts = table('count')
base, base_types = snapshot('base')
current, types = snapshot('draft')
source = Path('tests/fixtures/upstream/NAS/schema/nas_rules.proto').read_text()
v8 = {}
# Read original rule literals using the shared typed payload subset. Refuse
# unknown fields. Never parse prose or a rule ID to infer its behavior.
for block in re.findall(r'^  rules \{(.*?)^  \}', source, re.M | re.S):
    row = text_format.Parse(block, nas.NasRuleDefinition())
    v8[row.id] = row
assert len(current) == 833 and past.keys() == v8.keys() == base.keys() == current.keys()
assert len(early) == 205 and len(counts) == 28 and len(types) == 461
print('archive joins', len(v8), len(early), len(counts), flush=True)

aliases = {}
members = {}
sources = defaultdict(list)
for owner, m in types.items():
    for f in m.field:
        members[owner, f.name] = f
        p = opt(f)
        for a in p.alternate_iei:
            meta = m.options.Extensions[nas.MESSAGE]
            assert a.condition_rule_id not in aliases
            aliases[a.condition_rule_id] = (p.iei, a.iei, a.iei_width_bits, meta.message_type_code, meta.name)
        for key in (p.length_derivation_rule_id, p.count_rule_id, p.element_layout_rule_id,
                    p.placement_rule_id, p.delegation_rule_id, p.length_width_rule_id):
            if key:
                sources[key].append((owner, f.name))
assert len(aliases) == 8

# Blind projection. No registry, step IDs, numeric tag sorting or type-specific
# cases. Collapse real oneofs in declaration order. This predicts only the
# *local* actions. A nested business message can be atomic or a child call.
def project(m):
    seen = set()
    for f in m.field:
        if f.HasField('oneof_index'):
            if f.oneof_index not in seen:
                yield ('ONE_OF_VARIANT', m.oneof_decl[f.oneof_index].name)
                seen.add(f.oneof_index)
        elif f.label == f.LABEL_REPEATED:
            yield ('REPEATED_ELEMENT', f.name)
        elif opt(f).length_derivation_rule_id:
            yield ('LENGTH_FIELD', f.name)
        else:
            yield ('FIELD', f.name)
    yield ('END', '')


blind = {n: list(project(m)) for n, m in types.items()}
by_owner = {x.element_layout.element_message: x for x in current.values() if x.HasField('element_layout')}
assert len(by_owner) == 205
hist = Counter()
samples = defaultdict(Counter)
notes = defaultdict(list)
layout_rows, step_rows, rules = [], [], []
marks = defaultdict(set)
all_kinds = Counter()
links = set()
for owner, r in by_owner.items():
    m, rid = types[owner], r.id
    assert early[rid]['message'] == m.name
    old = list(flatten(v8[rid].element_layout.steps))
    ss = list(flatten(r.element_layout.steps))
    signature = [(kind(s), s.field) for s in ss if kind(s) != 'CONDITIONAL_BLOCK']
    names = [v for k, v in signature]
    expected = blind[owner]
    status = symbol(r, 'readiness').removeprefix('NAS_RULE_READINESS_')
    hist['name_match'] += names == [v for k, v in expected]
    hist['kind_match'] += signature == expected
    hist['old_steps'] += len(old)
    hist['steps'] += len(ss)
    hist['reordered'] += r != base[rid]
    hist['old_delta'] += identity(r) != identity(v8[rid])
    if len(old) != len(ss):
        print('step delta', m.name, len(old), len(ss))
    flags = set()
    for i, s in enumerate(ss):
        k = kind(s)
        all_kinds[k] += 1
        target = (owner, s.field)
        f = members.get(target)
        extra = set()
        if k == 'LENGTH_FIELD':
            rule = current[s.length_derivation_rule_id].length_derivation
            assert opt(f).length_derivation_rule_id == s.length_derivation_rule_id and slot(rule.length_field) == target
            if s.length_width:
                w = {nas.NAS_LENGTH_INDICATOR_ONE_OCTET: 8, nas.NAS_LENGTH_INDICATOR_TWO_OCTETS: 16}[s.length_width]
                if opt(f).bit_width:
                    assert opt(f).bit_width == w
                    extra.add('width-matches-field')
                else:
                    extra.add('width-in-step')
                    marks[rid].add(s.field)
                    prior, = [d for d in base_types[owner].field if d.name == f.name]
                    if opt(prior).bit_width:
                        assert opt(prior).bit_width == w
                        hist['new_width_dependency'] += 1
                    else:
                        print('preexisting step width', m.name, f.name, w)
                        hist['existing_width_dependency'] += 1
            elif rule.length_width_rule_id:
                extra.add('width-table')
            else:
                assert opt(f).bit_width
                extra.add('field-width')
        if s.element_layout_rule_id:
            child = f.type_name.lstrip('.')
            assert by_owner[child].id == s.element_layout_rule_id
            links.add(s.element_layout_rule_id)
            extra.add('child-type-match')
        if k == 'FIELD' and f.type_name.lstrip('.') in types and not s.element_layout_rule_id:
            extra.add('business-type-no-call')
        if s.count_rule_id:
            extra.add('count-at-call' if k == 'FIELD' else 'list-count')
        if s.length_from_field:
            left = members[owner, s.length_from_field]
            key = opt(left).length_derivation_rule_id
            if key and slot(current[key].length_derivation.measured_field) == target:
                extra.add('named-length-match')
            elif key:
                extra.add('regional-length')
            else:
                extra.add('raw-length-link')
        if s.octets:
            extra.add('explicit-octets')
        if s.shares_discriminator_octet:
            extra.add('shared-selector')
        if s.termination:
            extra.add(symbol(s, 'termination').removeprefix('NAS_LAYOUT_TERMINATION_'))
        if k == 'CONDITIONAL_BLOCK':
            extra.add('guard')
        if k == 'ONE_OF_VARIANT':
            extra.add('choice')
        if k == 'DISCRIMINATOR_OCTET':
            extra.add('separate-tag')
        if s.condition_rule_id:
            notes['guards'].append(s.condition_rule_id)
        flags.update(extra)
        samples['step_effects'].update(extra)
        step_rows.append(dict(rule=rid, owner=m.name, ordinal=i+1, step=s.id, kind=k, field=s.field,
                              evidence='|'.join(sorted(extra))))
    if signature != expected:
        flags.add('projection-delta')
        print('projection delta', m.name, 'names' if names != [v for k, v in expected] else 'action')
    # Distinguish abstract order, plain payload and a stricter no-ambiguity
    # subset. Agreement never licenses removal of a delegated/unsupported gate.
    if status != 'EXECUTABLE':
        bucket = status
    elif 'projection-delta' in flags:
        bucket = 'SPECIAL'
    elif not flags:
        bucket = 'PLAIN'
    elif flags == {'child-type-match'}:
        bucket = 'CHILD'
    elif flags == {'business-type-no-call'}:
        bucket = 'ATOMIC'
    elif 'guard' in flags:
        bucket = 'GUARD'
    elif 'choice' in flags:
        bucket = 'CHOICE'
    elif any(kind(s) == 'REPEATED_ELEMENT' for s in ss):
        bucket = 'LIST'
    elif any(kind(s) == 'LENGTH_FIELD' for s in ss):
        bucket = 'LENGTH'
    else:
        bucket = 'EXTENT'
    if bucket == 'PLAIN':
        # Do not silently promote old REVIEW / CONTROL just because
        # notes or previously materialized guards are absent in a tuple.
        if early[rid]['decision'] == 'PLAIN':
            hist['plain_carry'] += 1
            hist['plain_carry_steps'] += len(ss)
            hist['plain_delegates'] += any(opt(f).delegation_rule_id for f in m.field)
            hist['plain_wrapper_uses'] += sum(f.type_name.startswith('.ca.protocol.') and
                                              f.type_name.lstrip('.') not in types and f.type == f.TYPE_MESSAGE
                                              for f in m.field)
        else:
            print('hold plain', m.name, early[rid]['flags'])
        assert all(k in ('FIELD','END') for k, field in expected)
        assert all({d.name for d, v in s.ListFields()} <= {'id','field','kind','notes'} for s in ss)
    samples['layout'].update([bucket])
    samples['old_to_new'].update([early[rid]['decision']+' -> '+bucket])
    samples['layout_steps'][bucket] += len(ss)
    if marks[rid]:
        samples['width_owners'][bucket] += 1
    layout_rows.append(dict(rule=rid, owner=m.name, previous=early[rid]['decision'], bucket=bucket,
                            v8_steps=len(old), draft_steps=len(ss), draft_reorder=r != base[rid],
                            names_equal=names == [v for k,v in expected], actions_equal=signature == expected,
                            evidence='|'.join(sorted(flags)), widths='|'.join(sorted(marks[rid])),
                            projected=' '.join(k+'('+n+')' for k,n in expected),
                            observed=' '.join(k+'('+n+')' for k,n in signature)))
    notes[rid].append(bucket if bucket != 'PLAIN' or early[rid]['decision'] == 'PLAIN' else 'PLAIN-HOLD')
print('layout', hist, all_kinds, flush=True)
assert hist['steps'] == 903 and hist['old_steps'] == 905 and hist['name_match'] == 202
assert hist['plain_carry'] == 36 and hist['kind_match'] == 200
assert hist['reordered'] == 22 and sum(map(len, marks.values())) == 50
hist['guard_rule_ids'] = len(set(notes['guards']))
hist['step_child_targets'] = len(links)
hist['field_or_step_targets'] = len(links | {k for k in early if sources[k]})
save('layouts', layout_rows)
save('steps', step_rows)


def operands(e):
    which = e.WhichOneof('node')
    if which == 'operand':
        yield e.operand
    elif which == 'not':
        yield from operands(getattr(e, which))
    else:
        for part in getattr(e, which).operands:
            yield from operands(part)


for rid, row in current.items():
    old = past[rid]
    group = symbol(row, 'kind').removeprefix('NAS_RULE_KIND_')
    readiness = symbol(row, 'readiness').removeprefix('NAS_RULE_READINESS_')
    assert group == old['kind']
    delta = identity(row) != identity(v8[rid])
    samples['readiness'][readiness] += 1
    if delta:
        samples['changed_from_v8'][group] += 1
    if readiness != old['readiness']:
        print('status delta', rid, old['readiness'], readiness)
    detail = []
    if group == 'ELEMENT_LAYOUT':
        action, = notes[rid]
    elif group == 'CONDITIONAL':
        bindings = row.condition.bindings
        ops = [x for b in bindings for x in operands(b.expression)]
        if readiness == 'SEMANTIC_ONLY':
            action = 'metadata-only'
        else:
            assert all(slot(b.field) in members for b in bindings)
            samples['binding_scopes'].update(symbol(b, 'scope') for b in bindings)
            samples['binding_relations'].update(symbol(b, 'presence_relation') for b in bindings)
            both = all(b.scope == nas.NAS_CONDITION_SCOPE_BOTH for b in bindings)
            local = all(symbol(op, 'kind').endswith(('FIELD_VALUE','FIELD_PRESENCE')) for op in ops)
            if not both:
                action = 'keep-direction'
            elif not local:
                action = 'keep-external-evidence'
            elif old['verdict'] == 'VALUE' and not delta:
                action = 'value-relation-recheck-carrier'
            else:
                action = 'recheck-scope-or-dependency'
            # Identify expressions affected by the new outer/inner value boundary.
            touched = set()
            for b in bindings:
                refs = [slot(b.field)] + [(op.field.message or b.field.message, op.field.field)
                                          for op in operands(b.expression) if op.field.field]
                for ref in refs:
                    if ref in members and members[ref].type_name in {'.ca.protocol.'+t for t in ('Boolean','UInt3','UInt4','UInt8')}:
                        touched.add('.'.join(ref))
            if touched:
                samples['condition_wrappers'][action] += 1
            detail = [','.join(sorted(touched)), str(len(bindings))+' bindings', old['asn1_view']]
            samples['condition_transfer'][old['verdict']+' -> '+action] += 1
    elif group == 'ALTERNATE_IEI':
        a = row.alternate_iei
        assert aliases[rid] == (a.primary_iei, a.alternate_iei, a.iei_width_bits, a.message_type_code, a.message_name), rid
        action = 'alias-tuple-on-occurrence'
    elif group == 'LENGTH_DERIVATION':
        q = row.length_derivation
        assert slot(q.length_field) in sources[rid]
        if q.cases:
            action = 'operation-length'
        elif q.length_width_rule_id:
            action = 'width-linked-length'
        elif q.default_measure == nas.NAS_LENGTH_MEASURE_NAMED_FIELD_OCTETS:
            action = 'named-target'
        else:
            assert q.default_measure == nas.NAS_LENGTH_MEASURE_FOLLOWING_OCTETS_IN_ELEMENT
            action = 'following-region'
        assert not q.includes_length_field_itself
        detail = [q.length_field.field, q.measured_field.field, q.length_width_rule_id]
    elif group == 'COUNT':
        q = row.count
        f = members[slot(q.list_field)]
        reverse = q.count_field.message == q.list_field.message and opt(f).count_source_field == q.count_field.field
        assert f.label == f.LABEL_REPEATED
        action = 'operation-count' if q.cases else ('reverse-link' if reverse else 'keep-count-link')
        if reverse and not q.cases:
            value = opt(members[slot(q.count_field)])
            assert q.default_source == nas.NAS_COUNT_SOURCE_ENCODED_ELEMENT_COUNT
            assert value.bit_width in (4, 8, 16)
            lo = value.value_min
            hi = min((1 << value.bit_width)-1, value.value_max if value.HasField('value_max') else 1 << value.bit_width)
            changed = [n for n in range(1 << value.bit_width)
                       if (lo <= n <= hi) != (q.min_count <= n <= q.max_count)]
            hist['count_codes'] += 1 << value.bit_width
            if changed:
                action = 'reverse-link-extra-size'
                print('count domain delta', rid, changed[:10], len(changed))
                assert counts[rid]['decision'] == 'RANGE' and changed == [0]
            else:
                assert counts[rid]['decision'] == 'INFER'
        detail = [counts[rid]['decision'], q.count_field.field, q.list_field.field, str(q.min_count), str(q.max_count)]
        samples['count_transfer'][counts[rid]['decision']+' -> '+action] += 1
    elif group == 'LENGTH_WIDTH':
        action = 'keyed-width' if row.length_width.cases else 'constant-width'
        if not row.length_width.cases:
            producer, = sources[rid]
            assert opt(members[producer]).bit_width == 8
            assert row.length_width.default_width == nas.NAS_LENGTH_INDICATOR_ONE_OCTET
        detail = [str(len(row.length_width.cases))+' cases']
    elif group == 'CONSISTENCY':
        action = symbol(row.consistency, 'kind')
    elif group == 'DELEGATED_STRUCTURE':
        action = symbol(row.delegated, 'boundary')
    else:
        assert group == 'PLACEMENT'
        targets = [slot(ref) for segment in row.placement.segments for ref in segment.fields]
        assert all(t in members for t in targets)
        owner, = {n for n, field_name in targets}
        ordered = [n for k, n in blind[owner] if k != 'END']
        pos = ordered.index(row.placement.after_block) + 1
        assert ordered[pos:pos+len(targets)] == [n for _, n in targets]
        assert all(opt(members[t]).placement_rule_id == rid for t in targets)
        action = 'keep-relative-origin'
        detail = [row.placement.after_block, str(len(row.placement.segments))+' segments']
        samples['placement']['targets'] += len(targets)
        samples['placement']['segments'] += len(row.placement.segments)
    samples[group][action] += 1
    rules.append(dict(id=rid, kind=group, old=old['verdict'], old_status=old['readiness'], status=readiness,
                      typed_delta=delta, action=action, detail='|'.join(detail), spec_ref=row.spec_ref))
save('rules', rules)
samples['counts'] = hist
samples['steps'] = all_kinds
for title, results in samples.items():
    print(title, dict(results), flush=True)
(report/'summary.json').write_text(json.dumps(samples, indent=2, sort_keys=True))
