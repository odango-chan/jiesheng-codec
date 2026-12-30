def grouping(n,ms,rr,short,group):
    # Joint block = scheduling only. Preserve all component predicates.
    from collections import defaultdict
    def reads(x,owner):
        if x.HasField('operand'):
            f=x.operand.field
            return {f.field} if f.field and (not f.message or short(f.message)==owner) else set()
        result=set()
        for d,v in x.ListFields():
            if d.message_type and hasattr(v,'operands'):
                for child in v.operands:result.update(reads(child,owner))
        return result
    edits={}
    for r in rr:
        owners=defaultdict(dict)
        for b in r.condition.bindings:
            owners[short(b.field.message)][b.field.field]=b
        for o,by in owners.items():
            if o not in ms or len(by)<2:continue
            fs=ms[o].field;order={f.name:i for i,f in enumerate(fs)}
            if not set(by)<=order.keys():continue
            if any(group(o,fs[order[k]]) for k in by):continue
            ops=[b.expression.operand for b in by.values()]
            keys={op.field.field for op in ops}
            if (len(keys)==len(by) and keys<=order.keys()
                and all(fs[order[k]].type==fs[0].TYPE_BOOL and order[k]<min(order[v] for v in by) for k in keys)
                and all(list(op.integer_values)==[1] and op.operator==n.NAS_CONDITION_OPERATOR_EQUALS for op in ops)):
                for k in by:edits[o+'.'+k,'guard']=''
                continue
            for a,b in zip(fs,fs[1:]):
                if a.name not in by or b.name not in by:continue
                u,v=by[a.name],by[b.name]
                if u.expression==v.expression or u.scope!=v.scope or u.presence_relation!=v.presence_relation:continue
                lhs,rhs=reads(u.expression,o),reads(v.expression,o)
                if lhs & rhs or b.name in lhs or a.name in rhs:
                    edits[o+'.'+b.name,'joint']=True
    return edits

"""N. Only type/use relations and properties of the new input enter scheduling."""
def schedule(api,props):
    n,ms,fs,base,rep,group,short,bit,lens,counts,rr=api
    def ie(o):return o in ms and ms[o].options.HasExtension(n.nas_ie)
    def wire(o):return o in ms and ms[o].options.HasExtension(n.nas_wire)
    def fixed(o):return wire(o) and ms[o].options.Extensions[n.nas_wire].HasField('value_octets')
    def aux(o):return wire(o) and not ie(o)
    def edges(o):
        for f in ms[o].field:
            if f.type==f.TYPE_MESSAGE and short(f.type_name) in ms:
                yield f,short(f.type_name)
    def choice(o):return any(group(o,f) for f in ms[o].field)
    def blob(f):return f.type==f.TYPE_BYTES and not bit(f)
    roots=set(base())
    for o,m in ms.items():
        if not ie(o):continue
        if (any(rep(f) for f in m.field) or any((o,f.name) in lens for f in m.field)
            or any(aux(t) and not fixed(t) for f,t in edges(o))
            or (wire(o) and len(m.field)>1 and not choice(o) and any(blob(f) for f in m.field))):
            roots.add(o)
    for o,m in ms.items():
        if not aux(o) or fixed(o):continue
        if (any(f.type in (f.TYPE_MESSAGE,f.TYPE_BYTES) for f in m.field)
            and not (len(m.field)==1 and blob(m.field[0]))) or (o,'status') in props or choice(o):roots.add(o)
    # Include nested non-alternative structures even with fixed local extent.
    while True:
        before=set(roots)
        for o in before:
            for f,t in edges(o):
                if not group(o,f) and (aux(t) or choice(t) and not ie(t)):roots.add(t)
        if roots==before:break
    pub={o:'IE' if ie(o) else 'WIRE' for o in roots if ie(o) or wire(o)}
    # A type can be both a repeated item and a fixed IE. Its singular
    # occurrences still use IE coordinates and must not take the list path.
    for o in roots & base():
        if ie(o):pub.pop(o,None)
    extra={k:v for k,v in grouping(n,ms,rr,short,group).items() if k[0].split('.')[0] in roots}
    from collections import Counter
    assert Counter(k for site,k in extra)=={'joint':9,'guard':5},extra
    for o in roots:
        for f,t in edges(o):
            if not rep(f) and ie(t) and t in base():extra[o+'.'+f.name,'atomic']=True
    for (o,k),rule in lens.items():
        f=fs[o,k]
        der=rule.length_derivation
        if der.measured_field.field and 0<bit(f)<8:extra[o+'.'+k,'scalar']=True
        if der.length_width_rule_id:
            w=next(r.length_width for r in rr if r.id==der.length_width_rule_id)
            if not w.cases and w.default_width:extra[o+'.'+k,'width']=n.NasLengthIndicator.Name(w.default_width).removeprefix('NAS_LENGTH_INDICATOR_')
        if der.measured_field.field and rep(fs[o,der.measured_field.field]):
            extra[o+'.'+der.measured_field.field,'from']=''
    for (o,k),rid in counts.items():
        counter=next(r.count for r in rr if r.id==rid)
        if short(counter.count_field.message)!=o:extra[o+'.'+k,'counter']=''
    assert not (extra.keys() & props.keys()),extra.keys() & props.keys()
    print('N-ROOTS',','.join(sorted(roots)))
    print('N-PUBLISHED',','.join(sorted(pub)))
    return roots,pub,extra
