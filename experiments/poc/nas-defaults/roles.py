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
    extra={}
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
