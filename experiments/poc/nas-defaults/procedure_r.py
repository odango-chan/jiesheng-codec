"""Upper-layer decision witnesses. No policy input enters the byte decoder."""
import csv
from collections import Counter
from itertools import product
from pathlib import Path
import sys

root = Path(sys.argv[1])
with (root/'q-r-procedure.csv').open() as f:
    rows = list(csv.DictReader(f))
rules = {r['slot']: r for r in rows}
slots = [f'a{i}' for i in range(1,19)] + [f'b{i}' for i in range(1,7)] + ['b7A','b7B','b8','c1','d1','d2']
assert len(rules)==len(rows)==99 and list(rules)[:30]==slots
assert all(all(x.values()) for x in rows)
assert all(rules[x]['authority']=='6.3.2.4' for x in slots)

# The guard has already been diagnosed. Keep separate outcomes for a
# corrective action on success, a command rejection and a session release.
def resolve(case, default=False, new=False, other_rule=False, other_flow=False,
            incoming_duplicate=False, later=None):
    if case=='b4':return 'VOID'
    if case=='a4':return 'RELEASE83'
    if case=='a5':return 'RELEASE83' if default else 'REPLACE_AND_DEFER_RULE83'
    if case=='a6':return 'RELEASE83' if default else 'DEFER_RULE83'
    if case=='a7':return 'REJECT83' if default or new else 'REPLACE'
    if case in ('a9','a10'):return 'DEFER_RULE83'
    if case in ('a11','a14'):return 'IDEMPOTENT'
    if case=='a12':return 'REPLACE'
    if case in ('a15','a16'):return 'DEFER_FLOW83'
    if case.startswith('a'):return 'REJECT83'
    if case=='b3':return later or 'IDEMPOTENT'
    if case=='b6':return 'DEFER_FILTERS84'
    if case in ('b7A','b7B'):
        if not other_rule:return 'REJECT84'
        return later or ('DEFER_RELEASE84' if default else 'DEFER_RULE84')
    if case=='b8':
        if default:return 'RELEASE84'
        if not (other_rule or other_flow):return 'REJECT84'
        return later or 'DEFER_FLOW_AND_RULES84'
    if case.startswith('b'):return 'REJECT84'
    if case=='c1':return 'REJECT44'
    if case=='d1' and not incoming_duplicate:return 'REPLACE'
    if case in ('d1','d2'):return 'REJECT45'
    raise AssertionError(case)

expect = {
    'REJECT83':'a1 a2 a3 a8 a13 a17 a18',
    'RELEASE83':'a4',
    'REPLACE_AND_DEFER_RULE83 RELEASE83':'a5',
    'DEFER_RULE83 RELEASE83':'a6',
    'REPLACE REJECT83':'a7',
    'DEFER_RULE83':'a9 a10',
    'IDEMPOTENT':'a11 a14',
    'REPLACE':'a12',
    'DEFER_FLOW83':'a15 a16',
    'REJECT84':'b1 b2 b5',
    'IDEMPOTENT REJECT44 REJECT45':'b3',
    'VOID':'b4',
    'DEFER_FILTERS84':'b6',
    'REJECT84 DEFER_RELEASE84 DEFER_RULE84 REJECT44 REJECT45':'b7A b7B',
    'RELEASE84 REJECT84 DEFER_FLOW_AND_RULES84 REJECT44 REJECT45':'b8',
    'REJECT44':'c1','REJECT45 REPLACE':'d1','REJECT45':'d2'}
wanted={c:set(v.split()) for v,group in expect.items() for c in group.split()}
assert sorted(wanted)==sorted(slots)
with open('../r-decisions.csv','w') as f:
    wr=csv.writer(f)
    wr.writerow('case default new_default other_rule other_flow incoming_duplicate later_filter_rejection outcome'.split())
    for case in slots:
        seen=set()
        for flags in product((False,True),repeat=5):
            for later in (None,'REJECT44','REJECT45'):
                outcome=resolve(case,*flags,later)
                wr.writerow((case,*flags,later,outcome))
                seen.add(outcome)
        assert seen==wanted[case],case
print('R-cases',len(slots),'guarded decision combinations',len(slots)*96)

# A finite subset of §7. The arguments are diagnosed facts. Earlier
# terminal decisions cannot be replaced by a later procedure fault.
def gate(faults):
    for key,decision in [('short','IGNORE'),('ptiDL','STATUS47'),('psiDL','STATUS43'),
                         ('type','STATUS97'),('mandatory','STATUS96'),('conditionalInner','STATUS100'),
                         ('semantic','STATUS95')]:
        if key in faults:return decision
    return 'CONTINUE'
gates='short ptiDL psiDL type mandatory conditionalInner semantic'.split()
answers='IGNORE STATUS47 STATUS43 STATUS97 STATUS96 STATUS100 STATUS95'.split()
for mask in range(128):
    faults={x for i,x in enumerate(gates) if mask>>i&1}
    assert gate(faults)==(answers[(mask&-mask).bit_length()-1] if mask else 'CONTINUE')

# Same order witnesses as the Go round trips. Only delete and modify
# without filter changes are admitted. No implicit reordering by ID.
def evidence(w):
    assert w[:5]==bytes.fromhex('2e0100cb7a') and int.from_bytes(w[5:7],'big')==len(w)-7
    pos=7
    out=[]
    while pos<len(w):
        assert pos+4<=len(w)
        end=pos+3+int.from_bytes(w[pos+1:pos+3],'big')
        assert pos+4<=end<=len(w)
        op=w[pos+3]
        assert op>>5 in (2,6)
        out.append((pos,end,w[pos],op>>5,bool(op&16),op&15))
        pos=end
    return tuple(out)

def apply(events,initial):
    staged=dict(initial)
    for _,_,ident,op,dqr,count in events:
        if count:return 'NEEDS_PROCEDURE',initial
        if op==2:
            if staged.get(ident):return resolve('a4'),initial
            staged.pop(ident,None)
        elif ident not in staged:return resolve('a8'),initial
        elif staged[ident]!=dqr:return resolve('a1' if not dqr else 'a2'),initial
    return 'COMPLETE',staged

hdr='2e0100cb7a0008'
delete='01000140'
modify='010001c0'
left=evidence(bytes.fromhex(hdr+delete+modify))
right=evidence(bytes.fromhex(hdr+modify+delete))
state={1:False}
assert apply(left,state)==('REJECT83',{1:False})
assert apply(right,state)==('COMPLETE',{})
assert apply(left,{1:True})==('RELEASE83',{1:True})
assert apply(evidence(bytes.fromhex(hdr+delete+delete)),state)==('COMPLETE',{})
assert state=={1:False}
# A queued correction and unrelated sibling effects must not escape rejection.
def finish(actions):
    pending=[]
    for action in actions:
        if action.startswith(('REJECT','RELEASE')):return action,()
        if 'DEFER' in action:pending.append(action)
    return 'COMPLETE',tuple(pending)
assert finish([resolve('a10'),resolve('d2')])==('REJECT45',())
assert finish([resolve('a5'),resolve('b3')])==('COMPLETE',('REPLACE_AND_DEFER_RULE83',))
assert finish([resolve('b7A',True,other_rule=True)])==('COMPLETE',('DEFER_RELEASE84',))
assert resolve('b7B',other_flow=True)=='REJECT84'
assert resolve('b8',other_flow=True)=='DEFER_FLOW_AND_RULES84'
assert resolve('b3',later=resolve('c1'))=='REJECT44'
print('R-sequence 128 precedence subsets and ordered state witnesses passed')

# Classify every active change without upgrading a count to a parsed list.
totals=Counter()
with open('../r-routing.csv','w') as f:
    wr=csv.writer(f)
    wr.writerow(['wire','evidence','next_owner','action'])
    for line in Path('../r-replay.log').read_text().splitlines():
        if not line.startswith('Q-active '):continue
        _,wire,kind,*rest=line.split()
        w=bytes.fromhex(wire)
        if kind=='COUNT_CONTRADICTION':
            if w[3]==203:
                event,=evidence(w)
                assert event[3]==6 and event[-1]
                owner='UE_6.3.2.4'
                action='B5_CANDIDATE_NO_B2_INFERENCE'
            else:
                assert w[3]==201 and w[10]>>5==6 and w[10]&15
                owner='SMF_6.4.2.4'
                action='REQUEST_EVIDENCE'
        else:
            owner='PROFILE'
            action='BOUNDED_PROJECTION'
        wr.writerow((wire,kind,owner,action))
        totals[owner]+=1
assert totals=={'UE_6.3.2.4':300,'SMF_6.4.2.4':300,'PROFILE':38}
print('R-routing',totals)

# Establishment has different dispositions even for the same observed fault.
# Test the decision after a single guard holds, not guard satisfiability.
def establish(case,default,new):
    if case=='a6':
        return 'RELEASE83' if default or new else 'REPLACE'
    if case=='a8a':return 'REPLACE'
    if case in ('a8','a9','a10'):return 'DELETE_FLOW83'
    if case in ('a5','a7') or case=='a4' and not default:return 'DELETE_RULE83'
    if case.startswith('a'):return 'RELEASE83'
    if case=='b2':return 'DELETE_FILTERS84'
    cause={'b':'84','c':'44','d':'45'}[case[0]]
    if default:return 'RELEASE'+cause
    if case=='b5':return 'DELETE_FLOW_AND_RULES84'
    return ('DELETE_AFFECTED' if case.startswith('b') else 'DELETE_RULE')+cause

ecases=[k for k in rules if k.startswith('E.')]
assert len(ecases)==20
with open('../r-establishment.csv','w') as f:
    wr=csv.writer(f)
    wr.writerow(['slot','default','new_default','decision'])
    for k in ecases:
        for default,new in product((False,True),repeat=2):
            case=k[2:]
            # Relevant flags only. DQR is fixed by the guard in these cases.
            if case in ('a5','a7','a11') and default:continue
            if case=='b2' and not default:continue
            if case!='a6' and new:continue
            outcome=establish(case,default,new)
            expected=rules[k]['decision']
            if expected.startswith('EITHER_DEFAULT_'):
                expected=expected[15:].split('_ELSE_')[int(not (default or new))]
            elif expected.startswith('DEFAULT_'):
                expected=expected[8:].split('_ELSE_')[int(not default)]
            assert outcome==expected.removesuffix('_ON_SUCCESS'),(k,outcome,expected)
            wr.writerow([k,default,new,outcome])
assert establish('d1',True,False)=='RELEASE45' and resolve('d1',incoming_duplicate=True)=='REJECT45'
assert establish('a6',True,False)=='RELEASE83' and resolve('a7',True)=='REJECT83'
print('R-establishment',len(ecases),'case slots')
