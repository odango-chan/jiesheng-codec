"""Test-only descriptor interpreter for a bounded subset. No profile tables."""
from functools import lru_cache
import re

from google.protobuf import message_factory
import nas_ies_pb2 as ie
import nas_options_pb2 as opt
from core import options_pb2 as core


class Reject(Exception):
    pass


def need(test):
    if not test:
        raise Reject


def reject(fn, *args):
    try:
        fn(*args)
    except Reject:
        return
    raise AssertionError((fn.__name__, str(args)[:150]))


@lru_cache(None)
def choice(g):
    # Same symbol lookup as protobuf_author.keymap. No enum-order or PB-tag keys.
    m = g.containing_type
    e = m.enum_types_by_name[''.join(t.capitalize() for t in g.name.split('_'))+'Key']
    w = g.GetOptions().Extensions[core.CHOICE].BIT_WIDTH
    need(w > 0)
    names = {f.name: e.values_by_name[(g.name+'_'+f.name).upper()].number
             for f in g.fields if (g.name+'_'+f.name).upper() in e.values_by_name}
    by_code = {v:k for k,v in names.items()}
    assert len(names) == len(by_code) and all(0 <= k < 2**w for k in by_code)
    return w, names, by_code


@lru_cache(None)
def fields(m):
    return tuple(f for f in m.fields if not f.containing_oneof or
                 f is f.containing_oneof.fields[0])


@lru_cache(None)
def meta(f):
    o = f.GetOptions()
    seq = o.Extensions[core.SEQUENCE_OF]
    fmt = o.Extensions[opt.M].format or o.Extensions[opt.C].format
    fixed = list(o.Extensions[ie.CONSTRAINT].size.single_value)
    assert len(fixed) <= 1
    return (o.HasExtension(opt.C), {0:0, opt.LV:o.Extensions[opt.M].PREFIX_BITS, opt.LV_E:16}[fmt],
            8 if seq.format == opt.LV else 0,
            seq.COUNT.PREFIX_BITS if seq.HasField('COUNT') else 0,
            fixed[0] if fixed else None, seq.size.range.min)


def bits(n, w):
    need(0 <= n < 1 << w)
    return format(int(n), '0%db' % w)


def binary(raw):
    return ''.join(format(b, '08b') for b in raw)


def octets(s):
    need(len(s) % 8 == 0)
    return int(s or '0', 2).to_bytes(len(s)//8, 'big')


def frame(s, w, shared=False):
    if not w:
        return s
    n = len(s) - (4 if shared else 0)
    need(n >= 0 and n % 8 == 0)
    return bits(n//8, w) + s


class Cursor:
    def __init__(self, data):
        self.s = data

    def take(self, n):
        need(0 <= n <= len(self.s))
        a, self.s = self.s[:n], self.s[n:]
        return a

    def num(self, w):
        return int(self.take(w), 2)

    def region(self, w, shared=False):
        return Cursor(self.take(8*self.num(w)+(4 if shared else 0))) if w else self



def evaluate(e, raw, width):
    kind = e.WhichOneof('term')
    if kind=='PEEK':
        need(not e.ARG and e.PEEK.OFFSET==0 and e.PEEK.WIDTH==width)
        return raw
    if kind=='U':
        need(not e.ARG)
        return e.U
    need(kind=='OP')
    args = [evaluate(v,raw,width) for v in e.ARG]
    if e.OP==core.Expr.IF:
        need(len(args)==3 and type(args[0]) is bool)
        return args[1] if args[0] else args[2]
    need(len(args)==2 and all(type(a) is int for a in args))
    a,b = args
    if e.OP==core.Expr.LT:
        return a<b
    if e.OP==core.Expr.ADD:
        need(a+b < 1<<64)
        return a+b
    raise Reject


def relation(opts, repeated, scalar_width=None):
    assert opts.HasExtension(core.LAYOUT)
    layout = opts.Extensions[core.LAYOUT]
    # Only a leading slot in the current instance is supported in this experiment.
    need(layout.HasField('AT_BIT') and layout.AT_BIT==0 and len(layout.ListFields())==1)
    seq = opts.Extensions[core.SEQUENCE_OF]
    need(seq.HasField('COUNT') == repeated)
    w = seq.COUNT.PREFIX_BITS if repeated else scalar_width
    need(0 < w <= 8)  # finite audit bound, not a Language restriction
    limits = opts.Extensions[ie.CONSTRAINT]
    domain = limits.size if repeated else limits.value
    need(len(domain.range)==1 and not domain.single_value)
    r = domain.range[0]
    need(r.HasField('min') and r.HasField('max') and r.min<=r.max<1<<w)
    expr = opts.Extensions[core.DERIVE]
    if opts.HasExtension(core.DERIVE):
        need(expr.WhichOneof('value')=='COMPUTE')
        values = [evaluate(expr.COMPUTE,k,w) for k in range(1<<w)]
    else:
        values = list(range(1<<w))
    need(all(type(n) is int for n in values))
    need(set(values)==set(range(r.min,r.max+1)))
    return w,values


@lru_cache(None)
def slot(m):
    candidates = [f for f in m.fields if f.GetOptions().HasExtension(core.LAYOUT)]
    need(len(candidates)<=1)
    if not candidates:
        return None
    f, = candidates
    need(f.containing_oneof is None)
    scalar = None if f.is_repeated else int(f.message_type.name[4:])
    return (f, *relation(f.GetOptions(),f.is_repeated,scalar))


@lru_cache(None)
def token(m):
    if not m:
        return None
    for role in ('Fixed','Spare'):
        if role in m.enum_types_by_name:
            width = m.enum_types_by_name[role].values_by_name['BITS'].number
            if role=='Spare':
                return width,None
            v = m.enum_types_by_name['Constant'].values_by_name['VALUE'].number
            return width,bits(v,width)
    return None


def prefix(f):
    v = token(f.message_type)
    if v:
        return '?'*v[0] if v[1] is None else v[1]
    if f.message_type and f.message_type.name=='Boolean':
        return '?'


def disjoint(patterns):
    need(len(patterns)>1)
    for i,left in enumerate(patterns):
        need(any(b!='?' for b in left))
        for right in patterns[:i]:
            need(any(a!='?' and b!='?' and a!=b for a,b in zip(left,right)))


@lru_cache(None)
def alternatives(g):
    rows = {}
    for f in g.fields:
        pattern = ''
        if f.message_type:
            for child in f.message_type.fields:
                if child.containing_oneof or child.is_repeated or child.GetOptions().HasExtension(opt.C):
                    break
                s = prefix(child)
                if not s:
                    break
                pattern += s
        rows[f.name] = pattern
    disjoint(list(rows.values()))
    return rows


def resolve(rows, raw):
    matches = [name for name,pat in rows.items() if len(raw)>=len(pat) and
               all(b=='?' or b==v for b,v in zip(pat,raw))]
    need(len(matches)==1)
    return matches[0]


def size_bound(f, v):
    if not f.message_type and not f.enum_type:
        for r in f.GetOptions().Extensions[opt.M].size.range:
            need((not r.HasField('min') or len(v)>=r.min) and
                 (not r.HasField('max') or len(v)<=r.max))



class Trial:
    def __init__(self):
        self.evidence = None
        self.collected = []

    def consume(self, f, c, w, default=0):
        if c is not None:
            number = c.num(w)
            self.collected.append((f,number))
            return number
        if self.evidence is None:
            return default
        need(bool(self.evidence))
        owner, value = self.evidence.pop(0)
        need(owner is f and 0<=value<1<<w)
        return value

    def read(self, cls, raw):
        self.collected = []
        c = Cursor(binary(raw))
        x = cls()
        self.visit(x,c)
        need(not c.s)
        return cls.FromString(x.SerializeToString()),self.collected

    def write(self, x, evidence=None):
        self.evidence = None if evidence is None else list(evidence)
        wire = self.visit(type(x).FromString(x.SerializeToString()),None)
        need(not self.evidence)
        return octets(wire)

    def visit(self,x,c):
        m = x.DESCRIPTOR
        members = fields(m)
        special = slot(m)
        if not special:
            return self.walk(x,c,members)
        f,w,values = special
        if c is not None:
            k = self.consume(f,c,w)
            n = values[k]
            if not f.is_repeated:
                getattr(x,f.name).value = n
        else:
            item = getattr(x,f.name)
            if not f.is_repeated:
                need(item.HasField('value'))
            n = len(item) if f.is_repeated else item.value
            need(n in values)
            # Canonical inverse for the trial: least preimage.
            k = self.consume(f,c,w,values.index(n))
            need(values[k]==n)
        if not f.is_repeated:
            members = tuple(v for v in members if v is not f)
        before = bits(k,w) if c is None else ''
        return before + self.walk(x,c,members,{f:n})

    def atom(self,f, x, c):
        # Decoding has a cursor, encoding has the PB member.
        read = c is not None
        if f.enum_type:
            w = int(f.enum_type.containing_type.name[4:])
            return c.num(w) if read else bits(x, w)
        if not f.message_type:
            return octets(c.take(len(c.s))) if read else binary(x)
        m = f.message_type
        if read:
            x = message_factory.GetMessageClass(m)()
        t = m.name
        tag = token(m)
        if tag:
            w,fixed = tag
            if fixed is None:
                value = self.consume(f,c,w)
                return None if read else bits(value,w)
            if read:
                need(c.take(w)==fixed)
                return None
            return fixed
        if t == 'Boolean' or re.fullmatch(r'UInt\d+', t):
            w = 1 if t == 'Boolean' else int(t[4:])
            if not read:
                need(x.HasField('value'))
                return bits(x.value, w)
            x.value = bool(c.num(w)) if t == 'Boolean' else c.num(w)
        elif re.fullmatch(r'Octets\d+', t):
            n = int(t[6:])
            if not read:
                need(len(x.value) == n)
                return binary(x.value)
            x.value = octets(c.take(8*n))
        else:
            if not read:
                return self.visit(x, None)
            self.visit(x, c)
        return x


    def walk(self,x, c, members=None, sizes=None):
        read = c is not None
        wire = ''
        for f in fields(x.DESCRIPTOR) if members is None else members:
            g = f.containing_oneof
            if g:
                if g.GetOptions().Extensions[core.CHOICE].BIT_WIDTH:
                    w, forward, reverse = choice(g)
                    if read:
                        name = reverse.get(c.num(w))
                        need(name is not None)
                    else:
                        name = x.WhichOneof(g.name)
                        need(name in forward)
                        wire += bits(forward[name], w)
                else:
                    rows = alternatives(g)
                    name = resolve(rows,c.s) if read else x.WhichOneof(g.name)
                    need(name in rows)
                f = x.DESCRIPTOR.fields_by_name[name]
            conditional, inner, outer, cw, fixed, lower = meta(f)
            if sizes and f in sizes:
                need(fixed is None and cw and f.is_repeated)
                cw = 0
                fixed = sizes[f]
            # Fixtures only use tail presence and the first optional empty LV_E.
            # Their presence is cross-checked against the independent old projection.
            shared = bool(inner==4 and f.message_type and f.message_type.fields[0].enum_type
                          and f.message_type.fields[0].enum_type.containing_type.name=='Code4')
            if conditional and not (c.s if read else x.HasField(f.name)):
                continue
            if read:
                region = c.region(outer)
                count = region.num(cw) if cw else fixed if f.is_repeated else 1
                n = 0
                while (bool(region.s) if count is None else n < count):
                    left = len(region.s)
                    item = region.region(inner, shared)
                    v = self.atom(f, None, item)
                    size_bound(f, v)
                    need(not inner or not item.s)
                    if f.is_repeated:
                        need(len(region.s) < left)
                        getattr(x, f.name).append(v)
                    elif v is not None:
                        if f.message_type:
                            getattr(x, f.name).CopyFrom(v)
                        else:
                            setattr(x, f.name, v)
                    n += 1
                need(n >= lower and (not outer or not region.s))
            else:
                v = getattr(x, f.name)
                items = v if f.is_repeated else [v]
                for value in items:
                    size_bound(f, value)
                if not f.is_repeated and not token(f.message_type):
                    need(x.HasField(f.name))
                need(len(items) >= lower and (fixed is None or fixed == len(items)))
                body = bits(len(items), cw) if cw else ''
                body += ''.join(frame(self.atom(f, it, None), inner, shared) for it in items)
                wire += frame(body, outer)
        return wire


