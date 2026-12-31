# How to verify Jiesheng Codec

**#33 detailed plan accepted · #9 / #43 view obligations proposed**

<a id="joint-adequacy-review"></a>
<a id="assurance-layers"></a>
## 1.1 A round trip can hide the same mistake twice

Suppose the standard puts a flag in the high bit. Both the encoder and decoder use the low bit. Set the flag and clear all other bits. Our encoder writes `01` and our decoder reads the flag as set. The test passes. A peer expecting `80` reads the flag as clear.

| Who reads the byte? | Which bit? | Flag read from `0000 0001` |
|---|---|---|
| Our decoder | Rightmost | **1** |
| Peer following the standard | Leftmost | **0** |

We need two independent answers. **What does the standard require?** Read the clauses without consulting the Schema. **What does the Schema say?** Apply the language rules without correcting the declaration to match our expectations. Compare the two at A4. Then follow that same declaration all the way to the Python package.

![Figure 00 · What does a correctness proof have to show?](../../assets/verification/formal/00-overview.svg)

**Reading the diagrams.** Start on the left for the protocol and in the middle for the declaration. The two meet at A4. The right column follows the implementation. For a concrete example, jump to [the last byte of a QoS rule](#qos-walkthrough). For the proof itself, see [how the local checks fit together](#coverage-proof).

<details>
<summary>Figure 01 · Three claims that need different evidence</summary>

![Figure 01 · Three claims that need different evidence](../../assets/verification/formal/01-claims.svg)

</details>

<details>
<summary>Figure 02 · What can the two models share?</summary>

![Figure 02 · What can the two models share?](../../assets/verification/formal/02-independence.svg)

</details>

Scope matters. Record the protocol and language editions, role, entry, direction, supported inputs, representation, observable differences, costs, external assumptions and exclusions. Tie each artifact to its exact build. If a premise changes, recheck the claims that use it or prove the change preserves their meaning.
<details>
<summary>Symbols used in the argument</summary>

| Symbol | How to read it |
|---|---|
| Γ, L, P, T | Protocol scope, language, support Profile and service commitments |
| t, S, D | Source text with imports, interpreted model and published plan |
| WF, SourceWF, PlanWF | Expressible in L, supported by P, valid as a plan |
| u, v, M, π | Protocol request, source request, correspondence, result projection |
| Allow, Out | Outcomes the standard permits and outcomes the source gives |
| σ, Q, Runσ | Bound policy, budget and the execution under both |
| Rₛ | Required source calls. R alone denotes retained evidence |
| Tr, Need, final | Uncut traces, minimum prefix budget and terminal event index |
| Cut, full, denied | Expected outcome at a budget, either a full exit or the first denial |
| Obsₛ, Budget | Independently budgeted exits and their comparison with the expected set |
| T, single, promised | Commitment, whether calls share a configuration, and advertised sufficient pairs |
| Reach, Uniform, Service | Sufficient funds per call, one configuration per policy/environment pair and fulfilment of all commitments |
| Expressible, Supported | A witness in scope, and a witness also meeting Profile and service requirements |
| X, K, R | Effective values, end position and retained evidence |

</details>

[Outline](reviews/PROOF-OUTLINE-2026-12-30.md) · [Semantic Contracts](../language/semantic-contracts.md) · [Obligations and evidence](traceability/TRACEABILITY.md#assurance-map)

## A0 · How do we find a rule the Schema omitted?

A search starting from the Schema will never find a missing message. For NAS, begin with TS 24.501 V19.6.2 and the applicable edition of TS 24.007. Record exact editions and amendments before citing them. Keep the [two snapshots](../../../tests/fixtures/upstream/README.md) separate. NAS 2.4.0 uses Registry v8. NEWNAS 2.2.0 uses v6.

1. For each role, procedure and entry, follow the message table to the information element (IE), its format, table notes, exceptions and error handling. Inspect normative references in turn. A rule about sending cannot by itself determine what a receiver must reject.
2. Track edition, clause and context together. Revisit a citation if its applicability grows. Stop when no further applicable clause appears or a documented boundary applies. Record each source, decision, exclusion, conflict and delegated responsibility on the existing mapping.
3. A second reader starts from the standards and checks every exclusion. Trace back from each requirement to its source as well. A disputed clause leaves the corresponding conclusion open. A machine can check links and coverage in the recorded set. People remain responsible for what the text means and whether any requirement was missed.

<details>
<summary>Figure 03 · Where does the list of requirements come from?</summary>

![Figure 03 · Where does the list of requirements come from?](../../assets/verification/formal/03-clauses.svg)

</details>

## A1 · Can one input require both acceptance and rejection?

Consider two illustrative rules. Accept when the first bit is 0. Reject when the second bit is 0. The four cases in figure 04 expose two different problems. For `00` both rules fire and disagree. For `11` neither tells us what to do. Only `01` and `10` have a clear answer.

![Figure 04 · Can one result satisfy every active rule?](../../assets/verification/formal/04-rules.svg)

Use the reviewed protocol scope $\Gamma$ from [§5.4](../language/semantic-contracts.md#independent-domains). Before choosing a declaration, assign responsibility for possible requests. Include absent, malformed, overlong, duplicate and prohibited inputs, recoverable errors and requests the public entry must reject. Distinguish an explicit exclusion, silence in the standard and a decision still pending.

**Coverage.** For each rule record when it applies and which results it permits. Split on caller choices. Check overlaps and the uncovered remainder. After resolving justified priorities and exceptions, exhibit an input that activates each applicable rule and exception. Otherwise prove it unreachable from independent premises and revisit A0, or leave it open. A default can mask a condition such as x=2 on a single bit.

**Consistency.** A duty requires a result, a prohibition rules one out, and a permission leaves a choice within the other constraints. An exception changes only its named rule where it applies. One outcome must satisfy all remaining rules. The sets $\{a,b\}$, $\{b,c\}$ and $\{a,c\}$ overlap in pairs but share no element. Send the conflicting rules and input back to A0.

**Feasibility.** If two messages look identical up to the decision point but require opposite choices now, no online strategy can handle both without more information. Exhibit one strategy that respects the available facts, memory, order and earlier decisions for every input. Keep the other authorized choices in the specification. The Schema, Go implementation and samples cannot supply the expected answer.

## A2 · What does a three-bit declaration promise?

In figure 05 the field has type `uint32` and an explicit width of three bits. A2 reads the declaration. A3 determines how many bits to consume and what value they represent. A5 checks whether the tool actually read the option. If the protocol requires four bits, all three checks can pass and A4 still fails.

<details>
<summary>Figure 05 · Can an author write the intended structure?</summary>

![Figure 05 · Can an author write the intended structure?](../../assets/verification/formal/05-spelling.svg)

</details>

Read [Language](../language/language-design.md), [types](../language/type-system.md), [encoding](../language/encoding-rules.md) and [grammar coverage](../architecture/grammar-coverage.md) together. For each promised construct exhibit a legal spelling. Induct on declarations and the import graph. Resolve names by scope and type, distinguish absence from explicit defaults, apply only declared inheritance and override precedence, and check units, ordered members, references and cycles. Prove any two valid derivations agree up to irrelevant naming. Equal-priority conflicts without a rule have no unique interpretation. Carry source positions into the use graph. An abbreviation needs equality after expansion. Minimal spelling belongs to #34. Actual extraction belongs to A5.

Require existence as well as uniqueness modulo the stated equivalence. For every legal author-facing abstract combination a, construct a legal spelling t by structural induction in its binding environment and prove that interpreting t yields a. For example, a list wrapped as a CHOICE arm must distinguish active empty from inactive without introducing wire bytes. Establish rejection criteria for illegal combinations separately.

$$
\begin{aligned}
\operatorname{Legal}_L(t) &\Rightarrow \exists!\,S\colon \operatorname{Interpret}_L(t,S) \\
\operatorname{WF}(L,S) &\iff \exists t\colon \operatorname{Legal}_L(t)\land \operatorname{Interpret}_L(t,S)
\end{aligned}
$$

## A3 · Where should the next field start?

Take `01 AA BB`. The first byte gives the length of the value and a mandatory field follows it. A length of one leaves `BB` for the next field. Change the first byte to `02`. Reading two bytes still fits in the buffer, but the next field has disappeared. A proof about the length field alone misses the error.

![Figure 06 · How do local contracts cover the entire message?](../../assets/verification/formal/06-composition.svg)

For each child, check what it needs on entry and what it leaves on every exit. Where does reading resume? Which values are available? What has already been charged? On failure, which changes must be undone? The parent must have an answer for every allowed child outcome.

### How the proof works

Take a snapshot $c$ of the current node, the work still pending and the state. For a valid entry, $C_0(c)$ says at least one run exists and every maximal run ends at a permitted exit. [Semantic Contracts §8.4](../language/semantic-contracts.md#constructor-lift) defines each premise. Local checks one step. Calls lists every possible transfer with its trace prefix $p$ and next state $b$. Rank requires a strict decrease on each transfer.

$$
\frac{
 \operatorname{Local}(c)\quad \operatorname{Rank}(c)\quad
 \forall(p,b)\in\operatorname{Calls}(c),\ C_0(b)
}{C_0(c)}
$$

1. Count the work still pending, including returns and recovery. A loop can revisit the same node. Show that the remaining count or region shrinks, or that a finite phase advances toward its end. Use one well-founded order for ordinary and exceptional paths.
2. Each rule either exits or calls a smaller child. For **every** child outcome, show its postcondition satisfies the next step’s precondition or the required failure rule. Concatenate traces in order. Adjust offsets and resource peaks to the parent baseline. On return, check untouched bits and restored scope. On failure, unwind to the authorized handler or the root.
3. Read each derivation backwards to check every step is authorized. Then construct a derivation for each enabled case. If a prefix cannot continue, prove it impossible or show the specified error. This separates existence, all-path safety and termination.

| Rule | Local proof at each use |
|---|---|
| Primitive, shared bits | Induct on width against an independent bit formula. Check bounds before addition. Prove disjoint primary masks, complete cover, alias agreement and preservation of every other bit, even on rollback. |
| SEQUENCE, Nested | Induct on the remaining suffix. Transfer the exact cursor and only available facts. Restore scope and parent limit. Discharge the declared tail, including any returned remainder. |
| CHOICE, dispatch | Partition reachable typed keys including misses, ambiguity and short probes. Prove one consumer and no effects from inactive branches. Check inverse or canonical send keys independently. |
| Presence, Condition | Prove guard availability and scope before use. Separate false, unavailable and invalid. Absence preserves cursor. Do not use semantic-only facts as wire guards. |
| Length, region | Convert units once. Reserve required suffix space. Prove containment, exact return and independence from bytes outside the frame. For Encode measure selected content without assuming its own length, then prove fit and written size. |
| SEQUENCE OF, count | Track physical occurrences, complete parses and the effective ordered projection separately. Decrease remaining count, region or a bounded marker measure. Verify stop ownership, zero, last, excess, malformed tail and empty elements. |
| Delegate, opaque | Check range, capability and response type. Assume only the stated termination, effect and cost bounds. Preserve unknown data as required. Cover unavailable and failing delegates. |

**Ignoring an item still costs work.** Suppose the receiver may skip an invalid IE between two valid ones. Resume at its original verified endpoint with the remaining budget. Keep earlier values and raw order, but publish no facts from the ignored value. A truncated parent may remove the very boundary that makes a skip safe. If the next field fails, roll back uncommitted results while retaining required diagnostics and charges. Deleting the bad bytes and parsing again changes both offsets and cost.

At the root prove Pre for the initial state of every mapped request, including malformed input. The entry invariant requires a valid call frame, never successful parsing. Project the valid terminal derivations onto exactly Outₛ in both directions at logical cost, and onto the budgeted observations for each Q. Prove separately that no maximal path is stuck or infinite. A vacuous Pre or a single successful path cannot establish this bridge.

A3 reasons about source structure. A6 separately checks the plan graph and A7 checks execution steps. Neither can supply a missing A3 premise.

<a id="language-adequacy"></a>
<a id="single-witness"></a>
<a id="coverage-proof"></a>
## A4 · Does one Schema work for all required inputs?

Suppose one declaration handles ordinary messages but rejects a duplicate IE that must be ignored. Another handles duplicates but misreads an ordinary message. Both tests could pass if we switch declarations between tests. Which one could we ship? Neither.

**Keep one source throughout.** Fix the language version $L$, protocol scope $\Gamma$, runtime profile, supported entries, directions, representation and cost contract. Keep the actual text $t$ (labeled $s$ in the diagrams), its imports and the model $S$ that A2 assigns to it. Before seeing the results, agree on how to represent inputs and compare outputs.

![Figure 07 · What if one request has several representations?](../../assets/verification/formal/07-mapping.svg)

### Three checks for a single request

Let $d$ be the direction and $u$ a protocol request assigned to the source. $M(d,u)$ lists every agreed representation of that request. For a representation $v$, $\operatorname{Out}_S(d,v)$ contains all results of the source rules. The projection $\pi$ keeps the distinctions that the protocol requires, including errors, order and the exact endpoint.

| Question | Failure even if other tests pass |
|---|---|
| Can the caller express this request? | A required value has no representation. |
| Does every representation lead to an outcome? | The usual spelling works but the rules give no answer for an alias. |
| Is every outcome permitted? | The value is correct but the decoder consumed the next field. |

Read these three lines in the same order. Together they state Conforms for a single input under [§5.5](../language/semantic-contracts.md#domain-coverage).

$$
\begin{aligned}
M(d,u)&\ne\varnothing,\\
\forall v\in M(d,u),\quad \operatorname{Out}_S(d,v)&\ne\varnothing,\\
\forall v\in M(d,u),\quad \pi[\operatorname{Out}_S(d,v)]&\subseteq\operatorname{Allow}_\Gamma(d,u).
\end{aligned}
$$

If two requests share a representation, all its outcomes must satisfy both requests. Also start from the public interface and work backwards. For each exposed input, identify its protocol basis or justify its treatment as an extension, invalid input or exclusion. Otherwise an extra entry could accept a forbidden request unnoticed.

### Can we express this scope, and can this Profile support it?

MapOK checks the input and output correspondence and the division of responsibility. Reverse is the backward check above. $I_\Gamma$ covers all requests we owe a response to. $J_\Gamma$ is the part assigned to the source. Check the rest, including early rejection, at the designated entry. A4 checks this division and A8 verifies the actual behavior. A required value cannot disappear between the two.

A language may let you name a delegate that this Profile cannot use. Fix M and π and take both directions. Keep the interpretation environment fixed without assuming loader support. The first claim asks whether one legal text meets the protocol in this scope. The second requires **that same witness** to meet the support rules for Profile P and service commitments T. Neither claim proves that the loader works.

$$
\begin{aligned}
F(S) &\equiv \operatorname{WF}(L,S)\land\operatorname{MapOK}(S,\Gamma,M,\pi)\\
 &\quad\land\operatorname{Reverse}(S,\Gamma,M)\\
 &\quad\land\forall d,\ u\in J_\Gamma(d).\ \operatorname{Conforms}(S,\Gamma,M,\pi,d,u)\\
\operatorname{Expressible}(\Gamma,L)&\iff \exists S.\ F(S)\\
\operatorname{Supported}(\Gamma,L,P,T)&\iff \exists S.\ F(S)\land\operatorname{SourceWF}(P,S)\\
 &\qquad\qquad\land\operatorname{Service}(S,\Gamma,T).
\end{aligned}
$$

**Can the caller actually finish?** Under [Semantic Contracts §5.5](../language/semantic-contracts.md#domain-coverage), Service checks every supported Q against the first unpaid event (Budget) and separately requires a sufficient budget for each required call (Reach). Empty call or budget sets fail. Two calls needing (2,1) and (1,2) with only those two configurations available pass separately. Neither configuration works for both (Uniform). A4-COMMON-010 checks the declared envelope. A7-COMMON-011 repeats the check on each platform under Semantic Contracts §16.3, including loading and mandatory rejection.

**Change the delegate environment.** Even a single call might need (2,1) in one environment and (1,2) in another. With the two configurations above, Uniform holds separately in each environment. If one policy promises to keep the same configuration across environments, choose it before checking both. Neither works. [Semantic Contracts §5.5](../language/semantic-contracts.md#budget-traces) defines the cost calculation and quantifier order. [Semantic Contracts §16.3](../language/semantic-contracts.md#schedule-bridge) gives the obligation for plan execution.

A4-COMMON-011 separately ties each initial state and all its outcomes to the A3 derivations.

### How to find missing cases · A4-COMMON-003

![Figure 08 · How do we know no obligation went missing?](../../assets/verification/formal/08-generation.svg)

1. Save the exact claim before splitting it. Mark where it asks for a witness and where it says “every”. Include reverse, error and cost checks. Separately list the protocol rules and their complements, then walk the declaration from each entry. Record the path, branch, enclosing region, selector, occurrence, successor and each exit. A shared type may play different roles at two positions.
2. Match the two lists without dropping unmatched rows. Check combinations of conditions that can occur together, including error paths, aliases, budget cuts and recovery failures. If either side lacks a match, create an open question there. Matching only successful parses would erase the very cases we need to find.
3. Check both directions of the split. Every child needs an origin, and every premise of a parent needs a child or an explicit open goal. Induct on the formula and on A3 rules. Cover every atomic condition, the union of all branches and every exit of the preceding item. For a loop use an indexed invariant, proving its initial case, step and every exit. Repeat from the interface side. Keep the unsplit goal when coverage is incomplete.

### When does a split preserve the claim? · A4-COMMON-004

Suppose a field is optional. Proving the message correct when the field is present says nothing about the absent case. We need the other branch too, unless it is impossible or another proved case already covers it.

![Supplementary figure 18 · What goes wrong if a branch is missing?](../../assets/verification/formal/18-branches.svg)

Fix an arbitrary assignment to the shared variables. Let $\mathcal D=((H_i,G_i))_{i\in I}$ be a finite family of guards and branch goals. **Split** records two proofs. Every parent input reaches a case. Within each case its conclusion recovers the full parent goal. The second formula also requires a proof of each branch goal. Quantify local variables inside the corresponding goal.

$$
\begin{aligned}
\operatorname{Split}(H,G,\mathcal D)\ \iff\
 &\left(H\Rightarrow\bigvee_{i\in I}H_i\right)\\
 &{}\land\bigwedge_{i\in I}\left((H\land H_i\land G_i)\Rightarrow G\right).
\end{aligned}
$$

$$
\frac{\operatorname{Split}(H,G,\mathcal D)\qquad
 \forall i\in I.\ (H\land H_i)\Rightarrow G_i}{H\Rightarrow G}
$$

| Rule | Required bridge |
|---|---|
| Cases | Prove H implies the union of guards. On an overlap retain every active constraint or justify priority. Close a discarded cell only by contradiction from independent premises. |
| Witness | Construct a common representation or outcome, then check all conjuncts on it. Separate witnesses for incompatible conjuncts cannot be combined. Universal inclusion needs an arbitrary result, including failures. |
| Projection | Prove lossless recombination on shared keys and parent constraints, or retain the full relation. Two lists each fitting alone may overflow together. Independent bits permitting 0 and 1 do not establish that 01 belongs to {00,11}. |
| Composition | Instantiate A3 at the exact path. Supply child preconditions, the cross-field invariant and every return or failure continuation. A cyclic dependency needs a decreasing induction or a simultaneous invariant with a proved base and step. |
| Conjunction and disjunction | Prove every conjunct in the same case. For a disjunction establish at least one alternative per covered case. Keep mandatory behavior mandatory. |
| Quantifiers | Introduce a fresh arbitrary variable for a universal. Supply an existential witness using only earlier variables. Bind S, M, π, policy and any promised common configuration before branching. |
| Budgets and failures | For arbitrary Q split on sufficient funds or the first denial. Check success, rejection, recovery and failed recovery at every exit. No charge follows a terminal error. |

### How to put the proof back together · A4-COMMON-005

Pick any input. Find a case that covers it. Use that case to obtain a representation, then take **any** representation and **any** result and apply all the rules that hold for the input. Repeat for the reverse check and for budget behavior. Keep the same source, mappings, assumptions and observations throughout.

**Why the rule works.** Assume H. Coverage gives an index i. Its proof gives the entire Gᵢ and the corresponding implication gives G. With no indices, coverage requires a proof that H is impossible. If x can be 0 or 1, the single guard x = 0 fails coverage regardless of its proof.

**Generation and reconstruction.** Start Gen at the unmodified goal. A leaf retains its exact formula and context. For a step, record the parent, substitutions, children, and coverage and bridge obligations from Split. Generate recursively on each child, keeping unproved side conditions and unmatched cases as open leaves. For loops generate base, preservation, progress and all exit obligations. An induction reference must decrease strictly. Induction on the finite proof tree now recovers the saved root up to bound names. Open leaves give only a conditional result.

$$
\frac{}{\operatorname{Gen}(P,\{P\})}\qquad
\frac{\forall i.\ \operatorname{Gen}((H\land H_i)\Rightarrow G_i,L_i)}
{\operatorname{Gen}(H\Rightarrow G,\{\operatorname{Split}(H,G,\mathcal D)\}\cup\bigcup_i L_i)}
$$

Here P denotes a proposition and L a collection of goals. Gen(P,L) means the obligations L suffice for P. Index occurrences by path even when formulas coincide. The base keeps P open. The step retains Split itself, so dropping a guard never closes a goal. Discharge every leaf, including the side conditions. These two rules justify splitting implications. For another formula use True ⇒ P or ordinary logical rules. This establishes no complete automatic procedure for all true goals.

<details>
<summary>Figure 09 · How do we reconstruct the original claim?</summary>

![Figure 09 · How do we reconstruct the original claim?](../../assets/verification/formal/09-reconstruction.svg)

</details>

A hand proof must show its steps. Name the owner and scope of every trusted external assumption. A solver timeout, an undecided case or an unverified delegate premise leaves dependent claims open. A counterexample can disprove a universal claim. A passing sample covers only that sample.

### Relative expressibility for this Γ · A4-COMMON-006

The legal source we just checked is itself the witness. It covers all entries, both directions and valid, invalid and exceptional inputs together. The conclusion applies to this $\Gamma$. It does not extend to every declaration or every protocol. Conversely, if this candidate fails, another spelling or combination might work. A language gap requires ruling out every permitted way of expressing the requirement under the fixed convention.

<details>
<summary>Figure 10 · What can one source show for this scope Γ?</summary>

![Figure 10 · What can one source show for this scope Γ?](../../assets/verification/formal/10-witness.svg)

</details>

**Reusable result.** A new message using only established constructors supplies its own A0–A4 evidence and proves every use-site premise. Instantiate the same generic loading, compilation and runtime theorems only where versions, observations, resources and trust assumptions agree. A new wire rule invalidates affected instances until the rule and dependent paths are justified.

<a id="qos-walkthrough"></a>
### QoS Rules · Who owns the last byte? · A4-NAS-003

The six bytes below come from QC-04. Should `09` be a second filter identifier or the precedence P? Both readings reach the end of the buffer. Only one respects the count.

$$
\underbrace{\mathtt{01}}_{\mathrm{QRI}}\quad
\underbrace{\mathtt{00\ 03}}_{L=3}\quad
\underbrace{\mathtt{A1}}_{\mathrm{op}=5,\ n=1}\quad
\underbrace{\mathtt{03}}_{\mathrm{ID}}\quad
\underbrace{\mathtt{09}}_{P=9}
$$

| Byte offset | Bytes | Reading under the count rule |
|---|---|---|
| 0 | `01` | Rule identifier |
| 1–2 | `00 03` | The body occupies three bytes, offsets 3 through 5. |
| 3 | `A1` | Operation 5 selects the identifier list. The count is one. |
| 4 | `03` | This is the only identifier. Stop the list here. |
| 5 | `09` | One byte remains. Under the table-only reading it is P. |

[Existing audit](https://github.com/odango-chan/jiesheng-codec/blob/76a9f9b9bbd022b528088ba7f5369ac64c55f6f9/docs/validation/nas/nas-schema-mapping.md#qos-cases) · [QosRule](../../../tests/fixtures/upstream/NAS/schema/nas_5gsm_ies.proto#L1031-L1176) · [Registry](../../../tests/fixtures/upstream/NAS/schema/nas_rules.proto#L1601-L1743). Use byte offsets from the IE value and half-open intervals. This is a conditional structural example.

**A0–A1. Read the table before the Schema.** Check TS 24.501 table 9.11.4.13.1, note 1, filter rules, direction and procedure. Under the audited structural interpretation, operations 1, 3 and 4 select full filters, 5 selects identifiers, and 2 and 6 have no list. Check zero separately for 3 and 5. A selected empty list differs from an inactive list. For the tail distinguish no byte, P alone, P followed by the QFI octet Q, and the invalid shape Q alone.

**A2–A3. Read the actual declaration.** Locate the rule identifier, two-byte big-endian length $L$, shared control bits, list fields #6/#7 and tail fields #8–10. The snapshot wrappers stop at the end of the container. That rule can consume the `09`. The candidate correction stops only the outer list after $n$ items. The inner component loop still follows its own length. Keep the two versions separate.

**A4-NAS-005. Prove where the list ends.** Assume a complete frame, legal count, valid prefix and fixed tail policy. Let $w_j$ be the width of item $j$, $p_i$ the cursor after $i$ items and $r_i$ the minimum space still required by the rest of the rule. On every valid prefix show

$$
p_i=4+\sum_{j=1}^{i}w_j,\qquad p_i+r_i\le 3+L,\qquad 0\le i\le n.
$$

- Verify $L\ge 1$ and the enclosing bounds before reading the control byte. The list starts at offset 4. Before each item check its width and the required suffix against the remaining space. Advance by exactly that width. The remaining count $n-i$ decreases.
- Identifiers are one byte each. The list therefore ends at $4+n=5$. The body ends at $3+L=6$. This leaves exactly one byte for P. The receiver must retain identifier 3, P=9, no Q and endpoint $K=6$. If the requirement permits only success but the declaration demands both P and Q, its rejection violates the permitted outcome set.
- If fewer than $n$ identifier bytes remain, reject before reading past the bound. In QC-05 increasing the component length at offset 5 from one to two crosses endpoint 7. A byte from the next rule cannot repair it. Decide message recovery independently.

**A4-NAS-004 → A4-NAS-001. Reassemble the claim.** If sending this value is allowed, measure the control, identifier and P independently. Their widths add up to $1+1+1=3$. Reject a sixteenth item before narrowing the count. Check reserved bits by direction. Recombine the selector, parent length, tail, neighboring rules, failures, mapping and budgets. This proves only the conditional case above. Of 24 tail combinations, the snapshot admits 6 and the limited table reading admits 14. The eight differences and zero counts still require procedure review.

## A5 · Did the loader see the three-bit option?

If generation loses the three-bit option, the resulting DescriptorSet could be identical to the artifact of another legal source. The loader cannot distinguish two identical files. Check the original source, imports, tool version and generated artifact together. Then compare the reader’s actual interpretation with A2, including malformed data and every visible option.

<details>
<summary>Figure 11 · Did the loader read what the author wrote?</summary>

![Figure 11 · Did the loader read what the author wrote?](../../assets/verification/formal/11-admission.svg)

</details>

Under [§§2.5–2.6](../language/semantic-contracts.md#artifact-bridge) and [Compilation Design](../language/compilation-design.md), check dependencies, units, support and count references. Every logical load must have an outcome. For an admitted source every outcome must publish a complete well-formed plan. Where rejection is required, every outcome must give the specified error without publishing a partial plan, even briefly. Check budget denial separately.

**A5-COMMON-006** For each A3 use prove that SourceWF(P,S) implies the static parts of Local and Rank under the registered assumptions. For each dynamic guard identify the check before the dependent effect and its failure exit. A6 preserves these checks and A7 executes them. Reject an exhaustion loop admitting zero progress without another valid rank. V1 rejects recursive schema cycles. Bounded iteration does not authorize a recursive declaration.

<a id="review-cuts"></a>

**#10 · A-F1 to A-F3, open.** Fix the same source, occurrence, direction, rule and cost versions, input, delegate responses and budget. Reuse the [ledger](traceability/TRACEABILITY.md#review-cuts). On each success and failure path simulate both ways from source to IR, IR to plan and across each optimization. At every observable cut compare paid prefixes, next denial, scope, position, first fault, endpoint K, retained information R, recovery and publication. Failure must leak no staged value or output.

1. **A2/A3/A6.** For [send candidates](../language/semantic-contracts.md#candidate-keys), split by key evidence and induct over logical row prefixes. Prove that varying only non-key payload cannot change candidates or forward probe prefixes. The selected key on success must satisfy the full send relation. Compare denials around inverse, each comparison, child domain checks, exit assertions and commit. Early rejection of an unequal Pair is the counterexample. Include out-of-range Beta, explicit zero, missing key and receive-only cases.
2. **A3/A6.** Induct over consumed intervals for [field spans](../language/semantic-contracts.md#measure-span). Prove adjacency, disjointness and exact coverage from field entry to actual return. Derive assertion reachability with a tail, without a tail, on truncation, forbidden tails and inexact division. Prove that tail denial precedes length error and that length error precedes unrelated continuation. Separately check emission with no old assertion and with a stale one. Round trips alone cannot discharge this.
3. **A5.** Under the [admission order](../language/compilation-design.md#source-rejection), insert an unknown subfield inside a known option. Distinguish retained raw bytes, frontend loss and independently proven irrelevant metadata. Put an independent source error before or after it and compare first fault origin and stage. Check excluded restricted paths too. Rejection must publish no plan. Differences erased at generation still require independent artifact evidence.

[Finite counterexamples](../architecture/grammar-coverage.md#review-cuts) check only the indicated logical events and option observations. Instance conformance, actual compilation, arbitrary budgets and runtime refinement retain separate open obligations.

<a id="choice-proof"></a>
## A6 · May the compiler discard a legal choice?

Suppose the declaration allows A and B. The optimized plan permits only A. Even if every test produced A, compilation lost B. For each step below prove both directions. Everything the source permits survives, and the plan introduces no new behavior.

![Figure 12 · Which successes, rejections, recoveries and costs must survive compilation?](../../assets/verification/formal/12-compilation.svg)

For SourceContract → CoreSyntax IR and IR → each ProfilePlan separately construct a forward and reverse derivation simulation under [Semantic Contracts §16.4](../language/semantic-contracts.md#compilation-equivalence). Induct on the lowering rule and plan DAG, indexed by occurrence and continuation. Match entry identity, bindings, provenance, outcomes, rejections, recovery, error priority and observable cost prefixes. Optimization must preserve both simulations, including shared nodes, fused checks and policy precomputation. Losing B from {A,B} violates equality even if execution always picks A. A6 transports the A3 meaning without deciding whether it meets Γ.

## A7 · Which result must Rust return?

If the choice belongs to the caller, a request for B must still produce B. If the choice belongs to the implementation, it may consistently choose A. Fix the policy before the call. A failed attempt does not authorize switching policies, and ambiguity on Decode is not permission to guess.

Consider two steps costing 1 then 2 units. With just 1 unit available, step one runs and step two is denied. Swap the costs and step one is denied instead. The total cost is still 3. The first error and the amount already charged differ.

<details>
<summary>Figure 13 · How do we know Rust follows the chosen policy and stops?</summary>

![Figure 13 · How do we know Rust follows the chosen policy and stops?](../../assets/verification/formal/13-execution.svg)

</details>

Bind the [runtime](../runtime/rust-runtime.md#policy-refinement), build, configuration, cost version and realizable policy σ **before** quantifying over calls. Under [Semantic Contracts §16.3](../language/semantic-contracts.md#execution-adequacy) prove per-input progress to permitted success or required error with enough resources. With every supported budget compare the first denied precharge, prior detectable errors, peak and cumulative use, rollback and publication. Demonstrate that adequate resources are possible. Do not resolve ambiguous decoding by policy.

Relate buffers, cursor, call frames, masks, facts, loop indices and pending writes to the plan state. Prove initialization, step simulation under the same σ, decreasing silent steps and matching terminal observations on **all** maximal paths. Check Load separately, plus allocation, checked arithmetic, aliasing, panic boundaries, isolation and concurrency. Execution cannot switch to another permitted outcome after seeing a failure. Conditional round trips require compatible domains, normalization and preservation premises in both directions.

<a id="rust-source"></a>
### T8 · What would count as a proof of the Rust source?

**Batch 00 decision for review (#31, #59).** Apply [Semantic Contracts §§11–12](../language/semantic-contracts.md) to the engineering baseline [eb844ace](https://github.com/odango-chan/jiesheng-codec/commit/eb844ace93828a60fc0056adf5e7bd30dcb2baea). The first proof target is the checked scalar access and precharge path on x86_64-unknown-linux-gnu. No source, tool qualification, execution or proof is supplied here. Keep [claim identities and examples](traceability/TRACEABILITY.md#rust-binding) in the existing ledger. Use the [CI plan](../repository/repository-architecture.md#assurance-ci) for reproduction.

#### Select three separate builds

| Purpose | Fixed input for the first qualification | Evidence ceiling |
|---|---|---|
| Shipped semantics | Rust 1.101.0, edition 2024, release settings and [target matrix](../repository/repository-architecture.md#target-b1). Start with no optional core features, no default features and no test or proof conditional in the production path. | Reference for source identity and behavior. Every additional feature set or target requires its own binding. |
| Source refinement | [Charon bea3fcc2](https://github.com/AeneasVerif/charon/blob/bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9/rust-toolchain) on nightly-2026-11-25 lowers MIR into LLBC. Use the [paired Aeneas f06cd91e](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/charon-pin) Lean backend and its [Lean 4.38.0-rc2](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/backends/lean/lean-toolchain). | Kernel-checked theorem over the actual translation. Extending it to the Rust source requires the correspondence review below and named trust assumptions. |
| Bounded counterexamples | [Kani 0.69.0](https://github.com/model-checking/kani/blob/64ba3483a3c3383f5d6d1b2fc3360fc9b2799567/rust-toolchain.toml), beta-2026-12-22, [CBMC 6.11.0](https://github.com/model-checking/kani/blob/64ba3483a3c3383f5d6d1b2fc3360fc9b2799567/kani-dependencies). Pin the actual solver, build and options in each run. | Only the stated harness, input domain and bounds. No transfer to a different build by version proximity. |

Select Aeneas because it exposes the function body to the same logic as the semantic obligations. Keep [its supported subset](https://github.com/AeneasVerif/aeneas/tree/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95) narrow. Defer Verus and Creusot since either would add another specification and prover interface to reconcile. Kani can find arithmetic, bounds and rollback failures early. It cannot replace induction for arbitrary frames. If the translator rejects an idiom, preserve the rejected input and reduce the proof scope explicitly. Any refactor or alternative verifier needs a reviewed change.

<a id="lean-transfer"></a>
#### Which language results can be reused?

Keep #55/#56 independent. The [Language work at 06c13bcf](https://github.com/odango-chan/jiesheng-codec/tree/06c13bcfe0f5a0ae178c9eb25ac612a0a554e8a7) records the Lean 4.24.0 baseline only. Exclude its superseded entry and group ordering premises and all callers that depend on them. In an isolated proof build, pin both source closures, including backend libraries, Lake manifests and tool distribution digests. Re-elaborate the needed definitions and proofs from source, compare types, implicit binders, reductions and assumptions, and prove any representation bridge in the consuming environment. Do not reuse compiled modules across versions. Missing dependencies, a changed theorem or an unavailable RC block reuse. A port or a change to either pin requires its own review.

Use the [#56 review record](https://github.com/odango-chan/jiesheng-codec/blob/c89b8a2a6f8cf41bec4ea3c6470181f30e74abfd/docs/engineering/verification/traceability/TRACEABILITY.md#L315-L327) to select only the reviewed A3-COMMON-002/003 results at [00108462](https://github.com/odango-chan/jiesheng-codec/commit/0010846250a61b66e11f1592bbf05c257c34a803). Match the interpreted legal type, bit order, admitted live frame, independently resolved extent, authorized storage, ordered owners and scheduled costs. Apply FieldGate, SizedCopy and StringGate at their actual entry points. FieldRun.emit alone is an inner action. Closure imports an external interpretation only at a successful private handoff. Preserve the declared observation range. Source admission, concrete dispatch and external implementations need separate evidence.

- Replay [FieldGate.controls](https://github.com/odango-chan/jiesheng-codec/blob/0010846250a61b66e11f1592bbf05c257c34a803/formal/lean/FieldGate.lean#L144-L159). With zero steps, a one-bit send at 0 fails at region 0 for cap 0 and at the step precharge for cap 8. At one step the second charge fails with the first retained.
- Replay [GroupRun.preflight_controls](https://github.com/odango-chan/jiesheng-codec/blob/0010846250a61b66e11f1592bbf05c257c34a803/formal/lean/GroupRun.lean#L59-L77). With one byte, position 0, inner end 4 and two four-bit members, address bound 64 gives region 4. Bound 7 gives overflow 0. Neither attempt incurs a member fee, even with zero steps remaining.

Retain the [original audit](https://github.com/odango-chan/jiesheng-codec/blob/0010846250a61b66e11f1592bbf05c257c34a803/formal/lean/check.py) in 4.24.0. Rebuild the selected closure and [backend with mathlib](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/backends/lean/lakefile.lean#L4-L21) in the isolated RC environment. Verify the provenance of any same-version archive or rebuild it. Inventory all declarations and report the axioms actually reachable from each theorem. Start with only propext, Classical.choice and Quot.sound allowed. Audit any exception separately. A theorem with the wrong entry semantics can pass this audit. Require the controls above and the bridge proofs as independent gates.

Use the [partial work at 93542678](https://github.com/odango-chan/jiesheng-codec/blob/935426786294852ad279ce192018a4316ad8daa1/docs/engineering/verification/traceability/TRACEABILITY.md#L358-L364) only to select tests. The [earlier c89b8a2a run](https://github.com/odango-chan/jiesheng-codec/actions/runs/52986543720) failed in CallFunds, Allowance and Worklist. Do not import their conclusions from that revision. Distinguish two checks at one cursor by indexed site, carry parent holds into the residual allowance and unwind a retained successful sibling after a later failure. Check that undo was prepaid. A decreasing abstract worklist still needs a concrete transition for each return and zero-width iteration. Use Prepaid and Checkpoint to challenge any debit during refusal cleanup. Use CallSeen and InputBudget to test [first-touch coverage](../repository/directory-ownership.md#vector-v1) from physical spans, including retries. These input examples establish no output or general release property. Neither the concrete inspection order nor the continuation origin follows from Pending alone. No new #56 result is promoted here.

#### Define the source domain before extraction

Use safe, sequential Rust with unsafe forbidden in the core. Start with fixed-width scalars, enums, records, checked slices, explicit results and terminating loops with a variant. Check conversions, shifts, offset sums, products, counter changes and mask widths before access in every profile. Treat 64-bit full masks separately. Use checked range access. No wrapping, saturation, unchecked indexing, panic-based exits, unproved assertions or reliance on debug overflow traps. For the first shipping qualification select overflow checks on, panic unwind, 64-bit pointers and little endian. Record the effective flags and compare release and proof profiles. Keep unwind containment at foreign boundaries separate from normal errors. Reject any reachable panic, abort or undefined step within the stated domain.

<a id="model-admission"></a>
**Admit library models per resolved instance.** Begin with checked single-index scalar access, fixed-width operations and explicit precharge on caller-owned storage. These are candidates. Before proof credit list every direct and transitive library call, including wrappers, concrete trait instance, Rust body, translated definition, assumptions and review result. Unknown or mismatched entries block the dependent binding. For each mutable borrow prove unchanged writeback is identity, replacement changes exactly the borrowed range and preserves total length, and invalid access has no effect. Exercise empty and nonempty inputs, starts 0, 1, end and beyond, and check both untouched sides.

**Excluded at f06cd91e.** The [RangeFrom mapping](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/src/extract/ExtractBuiltinLean.ml#L1222-L1226) for `get_mut(start..)` uses [a writeback](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/backends/lean/Aeneas/Std/Slice.lean#L641-L653) that appends the old suffix to the new suffix. For AA 12 at index 1, returning B2 gives B2 12 where [Rust 1.101.0](https://github.com/rust-lang/rust/blob/4fe83d837d4fb63f0c49e9bf5c74ea07cb8ced25/library/core/src/slice/index.rs#L516-L528) gives AA B2. Even returning 12 unchanged gives 12 12. Reject that instance anywhere in the proof closure until a corrected mapping is pinned, independently reviewed and checked against the laws above. Other access forms require their own review. A complete axiom list cannot establish library fidelity.

Borrow immutable inputs for their declared lifetime. Keep scratch, writer, frames, budget and rollback journal private to the invocation. Reserve before fallible growth and establish cleanup capacity before mutation. Show that allocation failure follows its specified exit and leaves no partial publication. Explicitly identify host failures outside the promised environment. An infallible growth path inside a required call leaves that claim open. Share only immutable generations. Prove handle publication, old-generation lifetime, last release and interleavings separately. Sequential extraction gives no scheduler, allocator, atomic or FFI guarantee.

#### Relate one concrete invocation to one specification

Fix the input domain, direction, generation, σ, cost revision, target and limits. For every concrete reachable state c and related abstract state s, maintain the following relation.

| Concrete component | Required correspondence |
|---|---|
| Descriptor bytes, use IDs, IR, plan and tables | Recover source intervals, typed options, field identity, path, order, inverse and ownership after sharing. Bind the exact accepted generation or preserve the previous one on Load failure. |
| u8 slices, checked offsets, region stack, writer and journal | Same octets, bit origin, exclusive limits, cursor, active masks, pending writes and ancestor checkpoints. Adjacent untouched bits agree. |
| Typed slots, arms, facts and list frames | Same X, presence, K, R and supplied H where applicable. Preserve absence, zero, empty, physical and retained indices, and unresolved facts. Relate PB through the separate transport boundary. |
| Counters, reservations and owners | Match ordered logical events, paid prefix, outstanding holds, releases and peaks. Separately bound live backing storage, retained owners and cumulative allocation on the target. |
| Result or first error | Match phase, class, code, source or use path, bit including zero or no coordinate, first denied dimension, recovery scope and publication. Preserve the original failure through cleanup. |

Establish the relation at entry. Every concrete step must match the next permitted abstract steps with the same visible events or decrease a well-founded silent-step rank. Supply the rank for control, remaining bounded work and cleanup, including zero-width cases. Prove progress and termination on every maximal run. Separately establish success for each required admissible input and rejection for each required negative input under adequate resources. Across smaller budgets compare prefixes before effects and after rollback. No successful call may be replaced by divergence or blanket refusal. Check both directions of compilation preservation at A6 before specializing to σ at A7.

<a id="event-simulation"></a>
#### How to prove that refusal precedes access

For A7-COMMON-005 and A7-COMMON-003 use a simulation over control-flow locations. Derive the [reference schedule](../language/semantic-contracts.md#schedule-bridge) independently. For each reachable MIR edge record its matching LLBC block or path and generated expression, the active frame, indexed use, phase, event ordinal and related pre/post states. Include early returns and borrow writebacks. Check the edge partition is exhaustive. Prove each path fragment preserves the relation and emits exactly its reference segment. Internal steps must preserve protected storage, holds and observable history and decrease the silent rank. A fused operation must expose every intermediate refusal point.

| Cut | Obligation on the actual path |
|---|---|
| Address and frame | Resolve checked arithmetic and containment before charging the affected transfer. Preserve the first error and distinguish a missing coordinate from bit 0. |
| Admission and access | Every protected access is dominated by its successful atomic charge for that occurrence. Denial takes only the failure path. No access, hold, child call or partial debit for that event. |
| Return and settlement | Relate the returned value **and** the state after each borrow ends. Settle a verified reply once or record the stipulated upper bound. Preserve the indexed site even when a later check shares the cursor. |
| Undo and publication | Freeze the fault, use only prepaid cleanup, restore private state and ancestor holds, keep paid work and peaks. Publish once on complete success only. |

The [backend result](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/backends/lean/Aeneas/Std/Primitives.lean#L51-L84) has no built-in budget trace. A normal business rejection returns an outer success carrying [Rust Err](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/backends/lean/Aeneas/Std/Core/Result.lean#L7-L10) and the related final state. Exclude outer failure and divergence separately. If a translation erases a cut, prove the missing edge correspondence at the earlier representation or withhold the source claim. A write before denial followed by restoration must fail this check even when final bytes, charges and error match.

The [default interpreter](https://github.com/AeneasVerif/aeneas/blob/f06cd91e15348b9f52dd41a932ba96f5c3cfbb95/src/interp/InterpStatements.ml#L773-L794) can skip drops and cannot resume unwinding. For batch 01 require explicit cleanup on ordinary errors. Exclude paths relying on destructor effects for rollback, release or settlement, including indirect guards, unless separately proved. A guard-only rollback must fail qualification even without panic. Prove panic unreachable on admitted paths. Assess foreign unwind containment and actual resource release independently.

#### Bind the proof to a build

1. In the run record bind the full source commit and tree, crate, module, item path, concrete types and trait selections, callers and transitive callees. Include generated bytes, macro expansions, build script inputs and outputs, target, profile, environment, resolved features, cfg, flags, dependency locks and source digests. Link the claim, domain, policy, theorem statement and proof revision. Keep the evidence manifest outside the source it hashes.
2. Build the shipping path and extract the same production items from a clean checkout. Compare the resolved closures. Preserve stable compiler MIR, the extraction input, LLBC, generated Lean definitions and their hashes. Account for branch order, moves, drops, borrow ends, arithmetic, failure edges and library calls item by item. Require a reviewed mapping across compilers. A source hash alone cannot establish this. For Kani isolate harness-only changes and compare the reachable production path again.
3. State the theorem over the generated function itself. Regenerate in a clean environment, check the result against the recorded translation, and check the full proof closure. Inventory every declaration and transitive axiom, including generated helpers and opaque models. Reconcile against the [historical inventory](inventories/LEAN-THEOREM-INVENTORY.md) where reused. Its 357 explicitly audited names out of 375 cannot certify a new closure. Reject placeholders, unapproved axioms, missing bodies, unexplained skips or an unproved bridge.
4. Record the run, item correspondence, assumptions, counterexamples and independent review against each ledger claim. An unresolved compiler difference limits evidence to the translated model. Only an approved source correspondence with all required simulation lemmas and explicit assumptions can support conditional source refinement. A binary or installed wheel requires separate evidence.

#### Trusted computing base by claim

| Boundary | What the claim relies on | What remains to check |
|---|---|---|
| Semantics and inputs | Reviewed A0 sources, independent A1 requirements, accepted definitions and stated external premises | Check the interpretation and same-witness A4 scope. A proof cannot validate a mistaken requirement. |
| Lean theorem | Pinned kernel, its build and execution environment, admitted logical principles listed per theorem | Audit the whole closure and replay kernel checking. Treat any native computation oracle or serialization bridge as an additional trust decision. |
| Rust to theorem | rustc front end, borrow checking, MIR, Charon and Aeneas translation fidelity, [admitted library instances](#model-admission) and the cross-compiler correspondence assessment | List each unverified translation edge and external function contract. Prove the generated body and [event correspondence](#event-simulation) against the relation. These trusted edges prevent a machine-code claim. |
| Acquisition and delegates | Upstream protoc, descriptor definitions and supplied bytes for a claim beginning at bytes. Delegate behavior only under its admitted contract. | Reader D, custom options, admission, compilation, precharge and settlement remain obligations. Independently test generation loss and hostile replies. Never assume the reader under proof is correct. |
| Execution and delivery | Library internals, allocator, target ABI, compiler backend, linker and OS under named assumptions. PyO3, CPython, generated PB classes and packaging enter at A8. | Inventory unsafe dependencies, test ownership, isolation and installation separately. Exclude unverified foreign internals and concurrency from sequential results. |
| Supporting checks | Harness, Kani, CBMC, solver, vector parser, runner and artifact transport for their respective reports | Review assumptions, replay counterexamples and verify provenance. These tools cannot discharge an unbounded source theorem. |

On any changed premise, retain the earlier result at its original revision. Mark affected bindings stale, follow reverse dependencies through callers, claims and wheels, and rerun the affected checks. Unknown impact expands to the whole dependent closure. Reuse an unaffected result only with a recorded comparison of its inputs and assumptions. A new vector can expose a contradiction even with identical source. Reopen the first disputed premise and preserve the counterexample.

<a id="delivery-audit"></a>
## A8 · What does a Python caller actually see?

Suppose the Python adapter swaps 1 and 2 when reading a field and swaps them back when writing it. A round trip still passes. But a request to encode 1 reaches Rust as 2. This is the high-bit example again, this time at the interface.

![Figure 14 · Which Python package does the evidence cover?](../../assets/verification/formal/14-python.svg)

**A8-COMMON-005.** For Load, Decode and Encode check each actual request against $M$ and each outcome against $\pi$. Include recovery, diagnostics, the exact endpoint $K$, retained evidence $R$ and prescribed rejection at the entry. Where a plan has several entries, show which one is bound or how the bytes select it. If neither distinguishes two requests, leave that claim open. Do not assume extra caller context.

For the following two equations restrict $p$ to the agreed editable PB normal form with no assertions, and $x$ to faithfully exportable values. Here read projects just X from the adapter pair, and write builds a fresh editable object. Equality on the Python side allows only explicitly authorized differences. For direct submissions also prove the [assertion and delivery obligations](#public-api-proof). These equations alone cannot detect loss of H.

$$
\begin{aligned}
\operatorname{read}(\operatorname{write}(x)) &= x,\\
\operatorname{write}(\operatorname{read}(p)) &\equiv p.
\end{aligned}
$$

Check message and field identity, missing versus explicit zero, empty bytes or messages, order, inactive versus active empty lists, CHOICE arms and caller options. Check required errors outside the valid domain separately. A4 checks the abstract correspondence. A8 checks the real generated classes, version, adapter and the stability of the input between measurement and writing.

**A4-NAS-008 · A4-NAS-009 · A4-NAS-010** [Mapping §§6.1–6.2](../profiles/nas/nas-schema-mapping.md#pb-scalar-presence) keeps 367 candidates separate from 14 additional candidates (5+2+7). The 638 pairs break down as 14+75+46+41+12+450. The simulated collapse of absence and explicit defaults supplies counterexamples to an unrestricted inverse. The figure of 624 applies only if all 14 additional candidates pass together. No deletion is approved. Require joint recovery, no lost choices or diagnostics, and distinguish the seven decoder-only observations.

X carries effective values, K the endpoint and R required wire evidence and diagnostics. A human-readable view may show an ignored duplicate even when re-encoding X omits it. Display does not establish byte-for-byte replay.

<a id="storage-proof"></a>
### What must survive a change of storage? · #44

**[Ledger](traceability/TRACEABILITY.md#storage-cases) · Proposed, open for A, B and C.** Fix one admitted schema, plan revision, entry, direction, cost policy and visibility contract. Use the [storage designs](../runtime/rust-runtime.md#value-storage) and [NAS structural probes](../profiles/nas/nas-schema-mapping.md#value-cost). Let a layout's abstraction map read a well-formed store as a logical value, ignoring addresses, capacity and the order of internal allocations. Retain every promised distinction, including the selected empty arm. Allocation order is unobservable only to the extent permitted by the budget and diagnostic contracts.

1. **Representability.** Exhibit a valid store for every supported X. A store cannot denote two distinguishable values. Cover every accepted object and promised rejection separately at the PB boundary. A setter that loses an explicit zero refutes the adapter even if the Rust store is injective. Check absence versus empty, duplicate values with different parents and the 638 scalar pairs under their actual guards. No storage estimate licenses an implicit default.
2. **Construction and traversal.** Induct on the committed prefix at each frame. Relate plan-local keys and physical ordinals to their correct source and logical path. Match append, selected child return, ignored occurrence, nested unwind and publication. Show that visiting the abstract result enumerates each effective member once in the requested order. Reallocation, compaction and index creation must preserve that map. Reject a stale link that still points in bounds after a rollback and reuse. Preserve K, R, first failure, paid work and optional detail separately. On Encode compare the actual input and assertions with the independent send policy, including fresh values.
3. **Feasibility.** Prove bounds for live capacity, old and replacement blocks during moves, transient construction, rollback, payload owners and simultaneous Python objects. Check the largest encodable index, the reserved sentinel and one more element. Cut the budget immediately before and at each growth, copy and publication. Prove termination and isolation for concurrent results sharing one plan. Compare the same logical charges and first denied site. Different physical allocation counts are expected. Failure to realize a required configuration reopens the target guarantee.

**Future evidence.** After separate implementation authorization, bind each candidate to a build, descriptor, allocator and platform. Replay the same legal, malformed and recovering inputs. Separate cold Load, value-only Decode, retained views, sequential and random lookup, rendering, both PB directions and Encode. Measure capacities, allocation and reallocation counts, peak live bytes, copied bytes, crossing counts and latency distributions. Include one and multiple live results, with capture off, enabled and exhausted. Compare both successes and failures before ranking speed. Static probe totals establish none of these runtime claims.

<a id="rank-proof"></a>
### Does the bitmap recover the same child? · #44

**Proposed obligations.** Fix the [bound ordinals](../runtime/rust-runtime.md#rank-layout) and the [storage cases](traceability/TRACEABILITY.md#rank-cases). The following finite argument applies to one committed block. Applying it to all admitted layouts and real calls remains open.

**Local argument.** List the set positions of the mask in increasing order as i₀ through iₖ₋₁. Require exactly k payload words in that order. Exactly j set positions precede iⱼ, so rank(iⱼ) = j. The map is injective and covers all k words. A clear bit is tested before rank is used as an address. Otherwise an absent position before the next set bit could read that child's value. With k = 0 there is no read. This argument alone says nothing about which bits should have been set.

1. **Binding and composition.** Establish ordered use identity after sharing, source-to-ordinal reversibility and the selected arm at each occurrence. Induct over the committed child structure. Prove block length, child ownership, mask padding and list order. Direct placement additionally needs a proof that projection and recovery preserve every promised slot, or an explicit hole rule. Challenge positions 31/32 and 63/64, a high PB number, a set empty arm and two equal payloads under different parents.
2. **Transaction.** Insert a tentative lower ordinal after a higher one. Fail after shifting, while allocating a child and just before publication. Show that undo restores prior contents, links, masks and facts even with a reused offset. Retain the specified charges and first diagnostic. Include old and new allocations, scratch, undo space and cleanup in the target bound. An extra pass must not change logical charges, termination or failure order.
3. **Borrowing.** Relate each exported slice to exactly its admitted immutable byte range for its entire lifetime. Compare with an independent owned copy under the same budget and visibility promises. Release or mutate the source after return, keep an overlapping view, drop R before Detail and try a slice across the owner split. Require stable values or the prescribed rejection. No view may retain a dangling pointer or reveal hidden neighboring bytes. Account for all live owners until their last consumer leaves.

[Structural probes](../profiles/nas/nas-schema-mapping.md#rank-cost) check the finite indexing arithmetic. They cannot prove the full execution, binding lifetime or target memory guarantee.

<a id="builder-proof"></a>
### Does private construction refine ordered blocks? · #44

**Proposed.** For the same admitted plan, input and logical budget, compare [§20](../runtime/rust-runtime.md#builder) to staging under the same disposition rules. Fix sufficient physical capacity for the success comparison. For a physical refusal check bounded failure separately. Different capacity schedules can fail at different points. [Cases](traceability/TRACEABILITY.md#builder-cases) · [Finite evidence](../profiles/nas/nas-schema-mapping.md#builder-cost).

1. **Local lemma.** Before ordinal i, the first rank(i) words equal the stable filter of positions below i. Every live source from i onward remains intact. A clear bit reads nothing. For a set bit read the initialized source first and write at rank(i) ≤ i. No later source is touched. Induction gives exactly popcount(mask) ordered words, even for the empty mask. Independently prove that accepted occurrences set exactly those bits, that the tail is exclusive and that zero, absent and ignored retain their contracted distinctions.
2. **Relocation.** Maintain disjoint ranges [0,p) and [C−q,C). Growth to D preserves live front indices and maps each rear index j to D−(C−j). Prove checked sizes, initialization, mask padding, non-aliasing and preservation of every open checkpoint. At close, if t rear words yield u front words, prove u ≤ t or secure additional room first. This bound protects older frames. A separate copy-order argument must protect unread words in the closing frame.
3. **Composition.** Induct on accepted frame exits. Match staged children by occurrence path, including empty arms and ignored list elements. A failed transition must recover the previous logical parent and private ranges modulo relocation, keeping authorized R, work and peak effects. Inject failure before growth, after a low insertion and after child close but before parent acceptance. Check error priority and cursor behavior. At root compare X, required R, ordered views, formatted observations and PB projection. A discarded suffix must never remain reachable through an exported owner.

<a id="payload-proof"></a>
### When can a slice replace an owned copy? · #44

**Proposed refinement.** Compare [§21](../runtime/rust-runtime.md#payload) with a reference that copies each accepted projected value from the same stable input. At each use require the same decision, path, presence, selected arm and byte sequence. Compare contracted R separately. Given sufficient physical resources, require equal logical charges, first error and observable output under the same view policy. Prove bounded atomic failure separately for insufficient physical capacity. [Cases](traceability/TRACEABILITY.md#payload-cases) · [NAS evidence](../profiles/nas/nas-schema-mapping.md#payload-cost).

1. **Range lemma.** For n > 0 the first byte uniquely selects a side of I. Bounding n by that side's remaining length is equivalent to every byte being initialized and on the same side, assuming both regions are initialized prefixes. For n = 0 accept only (0,0) and read nothing. Test I,O independently from 0 through 8, d,n from 0 through I + O + 1. A per-byte oracle and the subtraction test agree on 9,180 cases, accepting 2,241 including 81 canonical empties. Separately challenge 2³², overflow in host address conversion and a shifted window base. This finite test does not prove machine arithmetic or authorization.
2. **Identity and release.** Establish per-use identity on the selected domain before lending. Mutate a TV-1 tag, move a conditional address, fragment a field or shorten its parent. A range proof alone cannot justify lending. Induct over pin, detach, rollback, publish and last release. Every reachable nonempty slice must name a live immutable generation. Rebinding preserves content and occurrence identity. Failed child or ancestor publication leaves no dangling reference and does not refund work.
3. **Consumers.** Compare value JSON and authorized dumps to their own copy-based projections. Vary hidden bits without changing permitted observations. Check parent and fragment aliases. Release the result before reading an exported PB and mutate the PB before rereading the original result in separate trials. Fail mid-export and under Detail exhaustion. Check that only private work disappears and every backing is charged once per live interval. Adapter lifetimes, target allocation traces and application-specific delegate identities remain open.

<a id="detail-proof"></a>
### Can the event table replace the observation tree? · #43 / #44

**Proposed refinement of [capture erasure and fidelity](#output-proof).** Use [§22](../runtime/rust-runtime.md#detail-layout), [the finite study](../profiles/nas/nas-schema-mapping.md#detail-cost) and [the scoped cases](traceability/TRACEABILITY.md#detail-cases). The reference is the authorized observation of the committed trace. Comparing two renderers fed the same erroneous table would miss a dropped occurrence.

1. **Structure.** For an Open at i require i < past ≤ parent end. The root ends at table length. Its interior partitions into its own facts and whole child intervals. At each row the open stack contains exactly the strict ancestors after popping completed intervals. Induction on interval length therefore recovers a unique ordered tree. Expand each Atom into one Open and one Piece under its eligibility conditions. Translate indices when comparing representations. Prove that every extra reference resolves to the intended committed occurrence and generation. A valid tree shape alone cannot prove that binding.
2. **Equivalence and rollback.** Relate each accepted occurrence, disposition, source range and X association in both directions. Keep bytes, summaries, aliases and derived facts distinct. Cut before and after each append, close patch, owner acquisition, remapping and recovery. Challenge an abandoned child index reused by a later sibling. Compare mandatory R, K, X, diagnostic, paid prefix, peaks and termination with capture off. Core failure wins even when optional storage is exhausted at the same boundary. A denied optional action must not leak a partial table.
3. **Visibility.** Compare two traces agreeing on all approved observations, including permitted shape and length. Their serialized projections must agree even when hidden source bits differ. Intersect visibility across aliases before emitting a summary, shared hex cell or diagnostic. Verify ordered fragment translation before sorting for display. Reject false completeness independently of equality on visible values.

**Finite checks only.** Enumerate ordered rooted trees of one to eight occurrences. The root is expanded. Each non-root leaf independently uses Atom or expanded form. Give each expanded occurrence a fact before and after its children. For 10,879 shapes and 203,455 rows the stack walk recovered all original parent indices. Every proper prefix with the original root end failed the root length condition. For all 65,536 (byte, visibility mask) pairs, complementing hidden bits preserved the masked value. These checks do not cover forged endpoints, actual redaction of labels, allocator isolation or implementation correctness.

<a id="lifetime-proof"></a>
### Which memory savings preserve the same budget decisions? · #44

**Proposed obligations.** Fix the revision, cost version, strategy, delegate contract, capabilities and consumer lifetime. Compare the [owner schedule](../runtime/rust-runtime.md#lifetime) with the [source budget trace](../language/semantic-contracts.md#budget-traces). See [NAS estimates](../profiles/nas/nas-schema-mapping.md#lifetime-cost) and [scoped cases](traceability/TRACEABILITY.md#lifetime-cases). Distinguish the following claims.

1. **Physical bound.** At every acquisition, transfer, publish, rollback and release, relate reachable handles to live allocation identities. Aliases do not add capacity. Relocation admits an extra live identity until transfer succeeds. Last release removes exactly one generation. Induction over these transitions yields the sum of capacities of the live set plus inline storage. Take the maximum over prefixes, including failed and cleanup paths. Add protected outstanding reservations for admission and prove that conversion to a live owner consumes the corresponding reservation. Include overlapping old plans, cancelled calls and external handles in the process claim.
2. **Logical preservation.** At every observable precharge compare all eight ordered requirements, charged prefix, first denied site and dimension, rollback and publication under the same supported budget. A schedule charging 2 then 3 and another charging 3 then 2 have equal totals. At a limit of 2 the first pays once and the second fails immediately. Equal final bytes or smaller capacity cannot repair this difference. Repeat with first-touch input accounting, nested reservations, recovery and cleanup. Prove that implementation-only growth cannot starve admitted logical actions.
3. **Deferred one-shot study only.** Exclude its savings from the initial snapshot budget. Condition on a successful render, a consumer requesting no further wire access and identical core ownership. Removing optional owners before PB construction can only decrease or preserve the live set if release requires no new allocation. Render and Decode prefixes are unchanged. Compare the delivered document, core and independent PB including failure visibility. A later dump, a retained input view or a policy requiring repeat access invalidates a premise of the full saving. Test these as counterexamples rather than inferring release from the end of rendering.

**Finite arithmetic evidence.** In 2,448 probes, replay the core and contiguous Detail schedules separately after fixed setup. Recompute 42,151 vector growth requests from old capacities and new requests. In each of 4,896 schedules a physical ceiling equal to its calculated Decode peak admits all such growth. One byte less denies the first growth attaining that peak. This comparison tests the capacity recurrence only. A physical denial during optional capture is not a core budget rejection. These checks do not exercise an allocator, protected cleanup, arbitrary malformed inputs, PB internals or the full logical trace.

<a id="descriptor-proof"></a>
### Protobuf reader, generated artifacts and transfer · #13 / #14 / #44

**PROPOSED · open obligations.** Apply the [current layers](#assurance-layers) to the [selection matrix](../repository/repository-architecture.md#descriptor-review) and [NAS cases](../profiles/nas/nas-schema-mapping.md#descriptor-cases). Retain the existing [obligations](traceability/TRACEABILITY.md#descriptor-cases). Earlier A3 / A5 distribution labels in #14 are historical. A5 checks actual generation and extraction. A8 checks installed distribution. Distinguish documentation, source inspection, finite calculations, executed witnesses and proofs.

**Edition 2023 delta · proposed.** Reuse the existing [NAS obligations](traceability/TRACEABILITY.md#descriptor-cases) for the [two cohorts](../profiles/nas/nas-schema-mapping.md#editions-presence). Use the same A0 evidence and independent A1 obligations. At A2 resolve the admitted edition, inherited defaults, overrides and actual group identities. At A3 check the inherited guard and assertion modes, including inactive uses. Do not change the protocol domain from the generated observations.

At A4 partition by direction, entry, use, arm and index. On the common representable domain compare output, endpoint, retained observations, diagnostics, first refusal and logical charge prefixes under matching policies and priced inputs. Account for distinct artifact costs separately. For each newly distinguishable pair exhibit the required result or rejection independently on each side of the pair. Never assign a lost caller intention to an old class. Check reverse coverage of every admitted object and each promised rejection. Compare adequate budget and the first insufficient budget. Keep the historical A4 run scoped to its proto3 input.

For A5 compare reader D with a pinned catalog and independent raw occurrences. Mutate role with equal count, reverse distinct SEND records, remove inherited defaults, substitute the old class under the same full name and alter an excluded key. Require detection in the layer that has the independent evidence. At A6 trace effective presence and use identities to each plan. At A7 test Load failure isolation, ordered error selection and atomic publication. At A8 run the actual adapter with X and H, on fresh exports and resubmitted inputs. A generated-class round trip alone covers only the PB observation.

1. **A2 → A5.** Independently enumerate required facts by source revision and import closure. Compare generation and extraction separately against [§2.6](../language/semantic-contracts.md#artifact-bridge). Remove an option at generation, then at extraction. An indistinguishable valid artifact defeats the first claim without implying Load can detect intent. An observable extraction loss fails the reader. Vary source information, retention, duplicate file names, missing imports, conflicting extension definitions and stale ambient pools.
2. **A5 fidelity.** For each reader compare exact occurrence records against the input and interpreted values against an independent catalog. In an isolated FieldOptions body reserve unregistered field 55001, wire type 0. The test key is `C8 ED 1A`. Compare payloads `01` and `81 00`. If both are admitted as irrelevant metadata, both denote 1 but the retained encodings must differ. If the profile disallows the latter, require its explicit rejection before publication. Add another field between occurrences, a nested unknown Codec field, conflicting singular keys, repeated SEND in opposite orders and a truncated length. Never equate duplicate logical keys with permitted repetition. Record all refusals by stage and path.
3. **A6 and A7.** From source identities check both directions through IR and every admitted plan. Compare agreed import order and variants with equivalent resolution. Require matching semantic projections and charges under equal priced inputs while retaining distinct artifact provenance. Keep declaration and repeated order observable. Drop all temporary descriptors and replay lookups from the published generation. Inject exhaustion before each reserve, during compaction and on reload. Preserve prior plans and the earliest admissible refusal. Verify peak live capacity by actual owner identity, allocation count, copied bytes and final release. Unbounded library work, an uncaught native failure or a retained temporary pool fails the proposed design.
4. **A8.** Compare direct transfer and any comparator on the same admissible domain. Check X and H before sending, independent editable exports, omissions, empty branches, explicit defaults and ordered duplicates. Log PB buffer creation, boundary calls, GIL-held intervals, backend temporaries and retained module storage separately. Require per-wheel provenance and clean installation. Swap stubs independently of classes and descriptors. Verify the real SKILL Python target for a normal nested field. Record keyword access separately. A stub mismatch invalidates typing evidence even if runtime results agree.

**Capture control.** Compare [off, detail and wire](../runtime/rust-runtime.md#capture-choice) with equal core budgets and isolated optional reserves. Project each trace onto core steps, charges, X, K, R and terminal outcome. Require equality even when optional capture fails. For off, count zero optional event allocations and zero formatting or PB calls before projection. Check the [capacity calculation](../profiles/nas/nas-schema-mapping.md#capture-cost) separately. Later time the same workloads with identical requests, native and Python paths, cold and warm runs, successful and rejected inputs, p50 and p95 latency and throughput. Do not attribute a change in requested work to the number of API names.

<a id="binding-proof"></a>
### Installed Python boundary · #13 / #44

**Proposed proof and test plan.** Fix the [binding](../repository/repository-architecture.md#python-rust-binding), support domain, artifact revisions, policy and budgets. Use the [ledger](traceability/TRACEABILITY.md#binding-cases) and [NAS cases](../profiles/nas/nas-schema-mapping.md#binding-cases). Reuse A0–A4 and the [public result obligations](#public-api-proof). A5 admits sources and bindings, A6 preserves their identities through lowering, A7 justifies native execution. A8 relates installed behavior to those results.

1. **Representation.** Against an independent field manifest, compare the selected entry, X and H before measuring. Partition absent, present default, selected empty message, optional empty list, ordered duplicates and ignored output fields. Require rejection of incompatible carriers before execution. Test wrong descriptor with matching name and missing required class at Load separately. Successful export yields a fresh editable value with empty assertions. Reimport preserves X in the agreed domain. Mutating either export cannot change the other or R.
2. **Outcome.** For every admitted snapshot compare the structured outcome with one native call under the same budget. Erase private work only. Inject failures at snapshot, first debit, rollback, result construction and final publication. Preserve the earliest selected cause, stage, path, bit 0 versus absence and resource dimension. Distinguish a recovered observation from a terminal fault. A failed handoff publishes nothing and performs no second call. Count core entries, including 0 on early rejection.
3. **Interleavings.** Fix the generation and input at capture. For each legal interleaving, project each call to an isolated run with its own reservation. Commit to the caller only at successful delivery. Show no shared mutable state or lock dependency across detach and attach. Pause two calls on the same and different instances, drop external references, replace the generation, fail one delivery and read an old child. Require live owners through the final read and eventual release of binding references. Test GC and failure exits. A timing test cannot prove isolation or lock ordering.
4. **Storage.** Track backing identities over time. At each phase sum capacity once per live allocation, then take the maximum. Check the copy ledger and count allocations separately. Vary capture, PB and document overlap. Exercise empty buffers, contiguous windows, read-only aliases, rejected strides and limits just below, at and above each threshold. Verify that optional work cannot move the core refusal prefix.
5. **Delivery.** For every claimed Windows, macOS and Linux combination record installed wheel, interpreter, ABI, backend, class and stub origins. Run outside the checkout. Check static inference, runtime identity and the real SKILL Studio Python definition target independently. Inject stale modules, wrong roots and missing stubs. Source navigation needs a separate location witness. Neither static success nor editor failure determines wire validity.

**[Dump marker](../runtime/rust-runtime.md#format-decision).** Compare semantic roles before rendering and display roles after projection. Require 0, 0 and 3 stars in the NAS, PFCP and NGAP candidate dumps. Map the NGAP control positions back to V, L and L respectively in the detail evidence. Independently vary disclosure. A hidden hex cell uses XX. A control marker must not reveal a protected role. Keep the earlier noninterference and document size checks.

<a id="public-api-proof"></a>
### Public projections and failure delivery · #9 / #43 / #44

**Proposed obligations, no execution claim.** Fix one installed artifact, source revision, root, operation, policy and supported binding. Use the [API proposal](../runtime/rust-runtime.md#public-api), [NAS witnesses](../profiles/nas/nas-schema-mapping.md#public-api-cases) and [existing ledger](traceability/TRACEABILITY.md#public-api-cases). Compare independent expected requests and outcomes before composing them.

1. **Input.** An admitted T and an observed carrier p must determine the intended entry and the exact pair (X,H) under [§4.4.1](../language/semantic-contracts.md#value-bridge). For equal X and distinct observable H compare the scheduled assertion verdicts and the entire earlier refusal prefix. An invalid carrier can fail at the boundary. A valid carrier with an inconsistent assertion cannot be rejected early by reflection. An ambiguous required entry blocks the binding.
   - **Staging versus execution.** Use the [guard and precharge cases](../profiles/nas/nas-schema-mapping.md#import-order-cases). Hold PB parent, selected arm, physical use and list index fixed. First compare the captured X and H to the submitted members without consulting the protocol guard. Then compare core decisions to §6.3 of the semantic contract. Mutate the importer to drop a supplied inactive zero in X, then in H. Detect both losses independently. For measured length 3 and asserted 2, force a refusal just before comparison. Compare the paid prefix, stage, path, first deficient dimension and absence of output. A converter that reports InvalidLength has jumped the schedule. With sufficient budget require InvalidLength at the scheduled check.
   - **Fresh typed construction.** For a [typed-only entry](../runtime/rust-runtime.md#typed-send), bind a fresh value without a generated class, prior Decode or R. Compare the same independent inputs through a separately admitted PB route with no assertions. With equal core policy and adequate staging, require identical X, empty H and the same core observations at each core budget. Charge host construction separately. Test zero, an omitted field, a present empty wrapper, a selected case and ordered duplicates. Reject a supplied assertion key at construction, a mismatched entry at use and a missing required capability at Load. A protocol error on well-shaped input stays in scheduled Encode.
2. **Editable projection.** For each faithfully exportable X, reading its fresh editable export returns (X,∅), where ∅ means no assertions. The reverse identity on PB applies only to the agreed editable normal form. For a direct checked submission preserve H through import and compare against its own send relation. Do not infer that exporting X reconstructs the original assertions, K, R or wire bytes. Receive-only observations stay in the snapshot.
3. **Execution and delivery.** Match each Python invocation to preflight refusal, a core result or failure, and its public delivery. Check operation, phase, code, path, offset including zero versus absent and first deficient dimension. An injected wrapper allocation failure after core success must fail delivery without publishing or retrying. Treat expected successful delivery under sufficient committed resources as a separate obligation. A host failure cannot count as a permitted protocol rejection.
4. **Views.** Cross capture off, detail and wire with all five view kinds. Hold core limits and protected resources fixed. Compare X, K, R, selected fault, charged prefixes and rollback with capture off. Vary only optional limits. For a nonempty approved document of N UTF-8 bytes, test N−1, N and N+1 with other limits sufficient. Only the first lacks capacity. Check no partial text, no fallback, no hidden alias, and stable earlier publications. Replay a render with more space, never Decode.
5. **Lifetime.** Drop the Codec, replace the generation and mutate one of two detached exports while retaining an X child. Check the remaining owners, old evidence and isolated parallel calls. Release the last view and check retained capacity by owner. Repeat with a mutable backing and a mismatched generated class on each supported installed target. A source-only fixture cannot discharge A8.

<a id="constructor-proof"></a>
#### From a source use to a Rust observation · #9

**PROPOSED · TO PROVE.** Join the [constructor responsibilities](../runtime/rust-runtime.md#constructor-review) to the [existing obligations](traceability/TRACEABILITY.md#constructor-cases). Pin the source revision, artifact, operation, supported entry and cost version. For [A6](#choice-proof) check both directions for every matching authorized policy. A plan retaining only A loses a permitted B even when every observed run chose A. For A7 check the concrete build under its bound authorized policy. Use the [support and composition rows](../architecture/grammar-coverage.md#support) for the A3 premises. Obtain expected outcomes from the directional contracts and independent witnesses. Deriving the expected trace by running the same specialized plan would miss a dropped action.

1. **Admission and compilation.** Starting at each reachable source use, follow its rule, guard and continuation through typed IR to the plan. Follow every resulting decision, expense and rejection back. Include rejected inputs up to their validation exit. Distinguish a source loss at generation from an observable loss during extraction. Reject a correspondence that reaches a shared body without identifying its incoming use.
2. **Execution.** At each related boundary compare cursor, region, frame, imports, pending facts and checks, physical and retained ranks, active masks, immutable input owners and checkpoint marks. An internal step may stutter only if it preserves every required observation and accounting boundary. Bound the number of such steps. For C8 close the induction on the acyclic invocation order. For C6 use the declared decreasing measure. A C10 step assumes only its admitted interface and bounded settlement.
3. **Charges and rejection.** For every new prefix maximum use the [schedule bridge](../language/semantic-contracts.md#schedule-bridge). Replay the exact threshold and each reachable first denial while holding earlier demands affordable. Compare the denied action, location, first deficient dimension, preceding usage and high-water marks. A denied precharge has no effect of that action. Failure after admission undoes provisional results while retaining paid work, first-touch coverage, attained peaks and required settlement. Include authorized recovery and terminal unwind separately. Compare live owners after unwind separately from attained peaks.
4. **Public result.** Require the root observation or the selected failure under that policy. Check X, K and R separately from editable PB and from presentation. Test a late failure after child success, a post-commit delivery failure and a projection failure after publication. The three stages differ in what may already have escaped.

For example, on [R2](../architecture/grammar-coverage.md#rc1-regressions) replace the first two comparisons with an indexed hit. The same selected row under ample budget does not discharge A6-COMMON-004. With one comparison affordable after key acquisition the reference has paid alpha, must deny beta at bit 24 and cannot enter its frame. A7-COMMON-005 requires that same prefix and denial even if the implementation never visits two physical table entries. This is a test specification. No Rust trace has been produced.

<a id="refinement-controls"></a>
**Targeted controls for #57.** Reuse the [existing ledger](traceability/TRACEABILITY.md#constructor-cases). Keep these obligations open until the corresponding evidence exists.

- **A5 and A6.** Apply the [two-key witness](../runtime/rust-runtime.md#entry-errors). Remove all distinguishing evidence and the canonical representative. Reject the binding at Load. Restore a required column and omit its value at Encode. Check the missing-field code and zero inverse, forward and body visits. Supply 05 to check exactly one inverse, a single forward traversal in source order and one emission. Also test an out-of-domain key before inverse and a key/arm conflict after inverse on a compatible fixture.
- **A6 and A7.** For [frame conversion](../runtime/rust-runtime.md#frame-access) vary the incoming origin while keeping the same relative position. Detect retaining 32 where 56 is required, translating twice, mixing bits with octets and using a frame after return. For the 4+4 group compare a tighter four-bit region with a tie at the input end. Expect OutOfRegion and TruncatedInput respectively, at the first excluded bit. With eight available bits and denial at acquisition expect ResourceExhausted at the start. An earlier paid nibble, partial write or successful first member on a failed group acquisition violates atomicity. Check independent sequential fields separately.
- **A7 and A8.** Use the [settlement control](../runtime/rust-runtime.md#delegate-settlement) in both directions. At step caps 7 and 8 compare zero versus one invocation, spent 4 versus 7 for the short reply, and an upper bound of 8 for unverifiable usage. Vary reply type independently of extent. An irreversible delegate fails admission. Fail the parent after a successful staged child. Check the verified peak of 6, no double reservation, no escaped child effect and no replacement of the first failure. Switch C9 from copying to borrowing while fixing the logical price. Only physical ownership and capacity may change under that assumption.

<a id="batch-b-controls"></a>
### Batch B · Design controls for the first delivery

**PROPOSED · TO PROVE.** Reuse the [ledger](traceability/TRACEABILITY.md#batch-b-cases). Fix the [target row](../repository/repository-architecture.md#target-b1), [event revision](../runtime/rust-runtime.md#cost-one), [capacity and grant](../runtime/rust-runtime.md#capacity-one), source and ordered response environment before comparing implementations. Derive each expected cut independently. These are design witnesses, with no implementation evidence.

1. **B-F1.** At Load after the call event and k successful scan events expect k descriptor bytes, 1+k steps and 4096+k allocated and live bytes. For a valid envelope of length N containing the A-F3 defect, use scan limits 0, N−1 and N. For positive N the first two deny at byte 0 and byte N−1 respectively. At N with all else sufficient reach source rejection. Also exhaust steps and scanned bytes together at the last byte. Descriptor wins, no component changes, unwind releases live storage and preserves the peak. Repeat exact and one-short cuts on every new prefix maximum through index, resolution, plan publication, Packet Decode and independent measured Encode. For R2 with one comparison affordable deny beta at bit 24. No second inverse or probe on emission. On Packet after reserving the writer, cross remaining (steps, output octets) of (1,0), (3,0), (10,1) and (11,1). Expect refusal at kind, refusal on group output, refusal on group steps and one staged octet respectively. Drop a parent or empty token, reread a shared token or debit a group member transfer separately. Each mutation changes the reference prefix. On the sixteenth EBI match separately deny the witness on steps and on space, then fund the witness but deny the final comparison. Check the retained path only on admission. Compare a physically summarized repetition with the logical unrolling on a residual repetition. Retain the C10 caps 7 and 8 as local controls after entry.
2. **B-F2.** Enumerate each row's required scope independently of price. Reject an empty set, missing root, omitted direction or a single over-ceiling required call. Require the scoped negative mutations to reach their declared rejection at the ceiling. Contrast the out-of-service 32 MiB plus one scan cut with a required A-F3 source fault. Compare Reach and the promised common maximum against the two-budget counterexample in [A4](#assurance-layers). Check omission, explicit defaults, zero, ceiling and ceiling plus one. With the full-inspection grant, complete evidence and other limits sufficient the NAS dump fits the default. Repeat 591/592/593. Revoke before each publication, including no-text and failure, then test revocation after publication. Hold a prior child across reload, deny a second lease and compare off versus exhausted optional capture under identical core admission.
3. **B-F3.** For each of the five wheels require an independent catalog and per-root comparison under §4.5 of the repository design. Exercise equal-count substitution, reordered SEND, inherited defaults, raw range loss, index limits, a missing dependency and a stale class or stub. Mutate one target tag, backend, lock or build flag at a time. A missing row, fallback backend or unobservable required unknown field defeats qualification. Carry A7 identity to each clean installation and keep A5 reader results separate from A8.
4. **B-F4 and B-F5.** Apply the [projection](../runtime/rust-runtime.md#error-one). RV-01 with 8 in the first three bits yields EncodeError with InvalidStructuredValue at bit 0. With ample budgets the A-F3 source orders select width on n or Frame.99 on body. Both yield LoadError with InvalidSource and no wire coordinate. For a valid but unsupported required construct expect UnsupportedRequiredConstruct. Cross negative and valid limits with foreign and compatible classes on to_pb. Expect two ArgumentErrors, one BindingError and one fresh export, no new core invocation and no lost snapshot.
5. **B-F6.** A delegate asking to increment a separately visible counter fails admission without invocation. For a pure or private-result binding, inject ancestor rejection, then in another run fail Python bytes materialization after native success. Compare respectively core failure and BindingError. Require no external transition, no retry and one settlement per admitted handoff. A successful call publishes once. A later failed format on a decoded snapshot cannot undo it.

<a id="freeze-proof"></a>
### Architecture review before freeze · #44

**Proof plan only.** Use [§24](../runtime/rust-runtime.md#freeze-review), the [NAS counterexamples](../profiles/nas/nas-schema-mapping.md#freeze-witness) and the [existing ledger](traceability/TRACEABILITY.md#freeze-cases). Preserve all 68 common obligations and their dependencies. The rows below select review questions without changing status or assigning new identifiers.

| Layer | Evidence needed at this boundary |
|---|---|
| A0 | Fix authority, source versions, artifacts, costs, capabilities and assumptions separately. Revalidate transfers when premises change. |
| A1 | Enumerate independent triggers in both directions. Give joint witnesses or justified exclusions and show decisions use available facts. |
| A2 | Expand options, defaults and overrides uniquely. Check path, owner, key, projection and binding types before lowering. |
| A3 | Compose the six responsibilities and message edges. Prove ordered checks, tail ownership, termination, recovery, first fault and atomic charges locally. |
| A4 | Reconstruct each certified root against independent requirements. Compare public observations, exact endpoint, sufficient budgets and rejection domains. Apply #39 only within the accepted #7 scope. |
| A5 | Show extraction preserves raw occurrences and imports, admission closes all paths including cuts, and rejection publishes nothing. |
| A6 | Relate source to IR then IR to every published plan in both directions. Include shared uses, inlining, measure/write, recovery and charge prefixes. |
| A7 | Simulate a fixed strategy in Rust, including cold and warm Load, concurrency, bounded storage, reachable limits and failure paths. Derive round trips only under compatible policies. |
| A8 | Relate actual installed calls, generated PB, exceptions, ownership and requested views to the matching scoped root. Check entry map M and result projection π on each target. |

**Induction.** Fix one admitted revision, policy, direction, operation and input. Derive the reference schedule independently through final commit or the first terminal decision. At each boundary relate the active use, bounds, cursor, facts, physical and effective indices, pending diagnostics, private writes, owners, reservations and evidence. An optimized step may group internal work only if every observable intermediate refusal is reproducible. On a child success propagate q. On a recovered skip restore the child, then commit one authorized interval and exactly the prescribed enclosing facts, including any physical duplicate marker. On terminal failure freeze the diagnostic, unwind to entry and retain prior charges. Apply the same relation to candidate publication at Load.

**Budget oracle.** Follow [§7](../language/semantic-contracts.md#charge-contract) and check descriptor bytes, input octets, output octets, depth, repeat instances, evaluation steps, cumulative allocation and peak live bytes in that order. Depth and live bytes are peaks. For each new positive prefix maximum test equality and one unit less, holding other limits sufficient. For simultaneous deficits choose the first dimension at the earliest violating step. With used = 4, held = 2, delta = 3 in evaluation steps and limits of 8 steps and 0 allocated bytes, a joint request also allocating 1 byte fails on steps. At 9 steps it fails on allocation. Neither action changes state or counters. At 9 and 1 it fits given zero prior allocation and sufficient remaining dimensions. Keep physical capacity and view limits separate.

<a id="single-view-proof"></a>
### Can we omit the materialized value? · #43 / #44

**DEFERRED · not proved.** For future qualification use the [one-document contract](../runtime/rust-runtime.md#single-view), [NAS scenarios](../profiles/nas/nas-schema-mapping.md#single-view-cost) and [ledger](traceability/TRACEABILITY.md#single-view-cases). Fix a supported entry, version, view, public disclosure policy, stable input, strategy, delegation behavior, budgets and target. A runs Decode with the necessary evidence and formats one document. Let π remove only the reusable handle and its future operations. B must satisfy Obs(B) = π(Obs(A)) for every admitted request, including malformed input, rejected requests and limits. The ordinary reusable API cannot be justified by this weaker projection.

1. **A5–A6 · eligibility.** For each use compute future readers on all legal continuations. Include alternative probes, ancestor rollback, scopes skipped by recovery, delayed list and width decisions, classification of related facts and paths through opaque delegates. Justify the retained bound and order per view. A path without evidence selects A before input consumption. Check both that every eligible schedule is sound and that every promised request still has a route.
2. **A7 · step relation.** Maintain the full logical X as a proof variable only. Relate cursor, frames, live facts, selected occurrences, diagnostics, K, R and ordered core charge prefixes. Two prefixes agreeing on B's retained state must give the same remaining required observations for every common continuation, counting pending output and undo records as state. Otherwise exhibit the missing fact and reject the optimization. Each private step must terminate and leave core state unchanged. At a rollback restore the authorized prefix and deferred set, never paid work. At root failure no observable byte has escaped.
3. **A7–A8 · observation.** On success compare the chosen version, capture status, document status, authorized diagnostics and final body under the [format rules](#format-proof). For JSON also compare the actual charged UTF-8 size and limit verdict. For tree and dump compare every byte. A renderer unable to match the required version's accounting must defer. Test the same public observations under protected substitutions, including a change in private work or space. Compare the absence of callbacks, partial writes and second executions on all exits.

| Challenge | Required result |
|---|---|
| Change a late length or the selected duplicate after a provisional child. Recover past an entire group. | No stale child, separator, summary or index. Keep the original fault position and authorized gap. |
| Hide the lower nibble after seeing the upper one. Move the largest authorized row start from 999 to 1,000. | Suppress the full hex cell when required. Recompute the entire block's width without revealing hidden extent. |
| Limit the NAS example to 591 / 592 / 593 bytes. Combine each with a missing final ABBA byte. | For complete input only 591 limits the dump. With truncation and adequate core budget all three report the core fault at bit 48 and no document. |
| Force optional exhaustion before a later mandatory check, during undo or at final assembly. | Preserve first refusal, required observations and protected cleanup. A provisional discarded suffix cannot alone change the final size verdict. |

**Performance gate.** Keep the same one-document facade, entry, input owner, output bytes, authorization, limits and Python conversion. Compare fixed capacity and identical growth separately. Include early and late failures, recovery, repeated fields and a no-view control. Record allocations, bytes moved, peak live and reserved capacity, maximum deferred state, rendering discarded, native CPU time, GIL time, p50 / p95 latency and throughput at fixed concurrency. Distinguish whole-call Python text delivery from the native phase. Establish equivalence before reporting speed. The structural calculations do not qualify any root.

<a id="last-reader-proof"></a>

### Last use, slot reuse and rollback · #43 / #44

**TO PROVE.** Refine the [single-view relation](#single-view-proof) for [§25.6](../runtime/rust-runtime.md#last-reader). [NAS intervals](../profiles/nas/nas-schema-mapping.md#last-reader-cost) check a finite packing calculation. [Traceability](traceability/TRACEABILITY.md#last-reader-cases) retains the existing obligations.

1. **A5–A6 · completeness.** In state s a fact is live if some admissible continuation can still read its current version before replacement, including a restored version after undo. Work backwards over normal, fault, delegate, recovery and retry-of-alternative edges. At joins union possible readers. Kill only the exact overwritten version after protecting any restoration. Bound loops by an invariant over active occurrences and pending aggregates. A valid certificate covers that live set at every reachable step. Prove availability of A for every uncovered request.
2. **A7 · sufficiency.** Relate every required fact in logical X and its evidence to an exact retained value or a proved sufficient summary. Include cursor, unresolved obligations, original order, typed presence, protected bytes, private output and ancestors' undo state. Two prefixes collapsed by that representation must agree on admissible continuations and residual observations for every common suffix. A distinguishing suffix invalidates the release. Replacing text with the same displayed characters cannot establish equality of typed facts.
3. **A7 · conditional minimum.** For fixed half-open intervals and interchangeable single slots, let m be the maximum number covering one event. Those intervals require m distinct slots. Process starts in order and reuse any ended slot. Opening a new slot implies every earlier slot is occupied at that start, so the algorithm never exceeds m. This establishes the exact minimum only for that set. Different widths, aliasing, simultaneous reads and writes, operand copies and changed schedules require a new argument. Price output growth, scratch, owners and actual overlap separately.
4. **A7–A8 · observation.** Compare every charged prefix, including work retained on rollback. Inject faults before and after the last read, undo, growth and root commit boundary. Match the reference first fault, K, R, authorized diagnostic order, capture and view statuses, byte limits and delivered bytes. Confirm zero published prefixes on failure. Vary protected facts with fixed public observations. Retention decisions must not introduce observable differences.

| Attempt to discard | Distinguishing test |
|---|---|
| First late operand or absence marker | Supply a second operand that makes the first decisive. Pair absent with explicit zero and a selected empty arm. |
| Earlier sibling or rollback version | Interpose an ignored occurrence in a physical adjacency check. Reject a child after editing an earlier private row and resume the parent. |
| Mask, origin or width | Vary the last protected contribution to a shared octet, local origin and last public offset across a width boundary. Compare the entire dump. |
| Scratch at sampled maximum | Add a repeated element, delayed delegate, deeper recovery and late core fault under tight output limits. Require independent bounds or preselection of A. |

These are planned challenges. An interval match does not discharge the semantic obligations or predict elapsed time.

<a id="dump-release-proof"></a>

### Early dump retirement and final padding · #43 / #44

**TO PROVE.** Refine [last use](#last-reader-proof) for the [private dump](../runtime/rust-runtime.md#dump-release). Compare with A at the same version, budget, target and disclosure. Use [NAS witnesses](../profiles/nas/nas-schema-mapping.md#dump-release-cost) and the [ledger](traceability/TRACEABILITY.md#dump-release-cases). No new claim about A0–A4 follows from storage counts.

1. **A5–A6 · carrier closure.** For every use site prove complete coverage and unique effective ownership after arm selection, including fixed bits, gaps, nested origins, missing contributors, end checks and recovery. Establish the last possible earlier insertion. A pair inventory is insufficient. Construct two suffixes that agree so far but change the final owner, hex visibility, last fragment or ancestor label. If either suffix survives without rollback, forbid releasing the affected row there.
2. **A7 · inductive invariant.** Divide reference rows into a staged prefix modulo left padding, a bounded unresolved suffix and future rows. Include pending hidden runs and deferred events. Each step preserves physical order and logical parentage. Every checkpoint reconstructs the corresponding prior partition, carrier, versions, open paths and width counters. A pure append can discard its suffix. Restore any earlier edits before resuming. Undo leaves the paid core prefix and physical high-water marks intact.
3. **A7 · alignment lemma.** For surviving aligned rows with provisional widths uᵢ, direct formatting at w adds exactly w − uᵢ leading spaces to each staged row. Sum to n × w − s. For a backward move the destination start of each row is its source start plus preceding nonnegative padding. Locate the source boundary before overlapping moves. No unread preceding bytes may be overwritten. Prove unique classification, UTF-8 preservation, exact LF placement, checked length arithmetic and bounded termination per independent block. Exclude marks inside a moved block.
4. **A7–A8 · resource and outcome.** Prove availability of protected core pages through every optional exhaustion and bound outstanding versions, copied bytes, alignment growth and concurrent owners. Compare exact logical charges, first refusal, capture and view statuses, K, R, diagnostics and final bytes. A speculative overrun later rolled back cannot become an irreversible public refusal. A later core error wins. No prefix escapes. If matching the reference requires an unavailable resource guarantee, select A before consuming input.

| Challenge | Required observation |
|---|---|
| NAS octet 3, hidden low bits, intervening header | First hex is XX for a protected contribution. No premature clear cell or duplicate offset. Vary the hidden value and compare the complete public observation. |
| 999 → 1000 → undo, then a different coordinate space | 592 → 604 → 592 bytes for the layout witness. Restore the old maximum and separator. The new space computes its own width. |
| Suppressed list item, interrupted parent and delegate failure | Restore indices and [continued] identity, drop rejected descendant text, keep the authorized event at its true owner. |
| First spill, another spill, allocation failure and late truncation | Check 4 / 5 and 12 / 13 live slots per pool. Exercise before and after rollback and alignment. Preserve the reference failure order and isolation. |

The finite calculations test the cost model. They do not prove the release conditions, certify a renderer or measure elapsed time.

<a id="format-proof"></a>
### Formatted Output · review obligations for #43

**Proposed, not proved.** Apply the [document contract](../runtime/rust-runtime.md#format-contract), [examples](../runtime/rust-runtime.md#format-examples), [NAS controls](../profiles/nas/nas-schema-mapping.md#format-cases) and [ledger](traceability/TRACEABILITY.md#format-cases). Retain the [core non-interference obligation](#output-proof). A faithful value can still disclose a secret or attach the wrong span.

1. **A6 → A7.** Independently derive the permitted occurrence set from source uses and the committed trace. Relate the wire row and the value path separately after sharing and rollback. Require exact coverage once per authorized physical bit, including padding and concealed bands. Exclude summary and reference edges from the count. For fragmented pieces compare the ordered origin map as well as the set of bits. Equal coverage alone permits swapped fragments.
2. **A7 → A8.** Fix snapshot, kind, version, policy, budget and binding. Compare parsed JSON objects with a duplicate-key rejecting reader. Check array order exactly. Check tree and dump as UTF-8 bytes with no implicit terminal newline. Erasing detail yields the authorized value. Reconstruct each visible bit from the dump and compare with its authorized input owner. Validate hidden cells against policy, never against a fabricated zero. Confirm that incorrect evidence is rejected before publication.
3. **Two-run confidentiality.** Hold all public facts equal in two committed snapshots, including explicitly released existence and extent. Vary only protected contents. With identical public requests and limits the observable response must agree in status, code, kind, version, text and byte count. Repeat after changing a hidden length when length is private. A coordinate difference, number of markers, threshold failure or exception identifying the changed field is a counterexample. If private work or capture volume could distinguish the runs, require a safe bounded projection or deny the entire affected request class uniformly before rendering. Never branch the denial on the secret. This compares views, excluding access to X itself, time and host channels.
4. **Compatibility and resource boundary.** Replay each supported version with a pinned consumer. Reject an unknown major, unsupported exact minor or unrecognized mandatory member. Vary defaults across reload without changing retained snapshots. Revoke access before retrying a cached view. For rendered size N test N−1, N and N+1. Only the first lacks output space. Account for escape expansion, line separators, indentation, masks and all staging. Repeat with capture failure, malformed mappings and an independently failing core. No partial document or implicit retry is allowed.

**Hierarchy and wire order.** For [Dump 2.0](../runtime/rust-runtime.md#dump-layout), compare a separately prepared sequence of (space, bit, owner occurrence, role, disclosure) with the printed rows. Erase presentation-only lines and expand compressed ranges. The sequence must be identical to the authorized one. A second check must reconstruct the visible ancestors, selected arm, list index and local meaning of each labeled row. Equality of the masks alone would allow a misplaced label. This is a review relation on the display fixtures, not a new public parser.

- At a structural header, retain the previous physical cursor. Opening a selected arm on a bit row uses the selector's ownership once. A continuation needs an existing octet in the same space, no overlap, the next bit in order and a consistent disclosure mask across the entire cell. Decide the cell before emitting its first row. A new column width cannot depend on hidden positions.
- At a boundary, pop to the common parent by occurrence identity. A reopened fragment retains its original owner. Do not count the extra header as another list item. In a hidden subtree compare visible depth, blank lines, indentation, scope count, width, labels and denial thresholds across the two runs. A hidden item must not leave an identifying indentation gap.
- Reject an orphaned NAS continuation, a PFCP group [1] nested under [0], a PDR ID attached to the wrong group, the two NGAP length labels at the same depth and a hidden low nibble revealed by the earlier hex cell. Also compare a four-digit public offset with a three-digit one and a split field resumed after another sibling. These are acceptance controls, not executed runtime tests.

**Ignored framing.** In the [three-item control](../runtime/rust-runtime.md#ignored-occurrence), reconstruct physical ordinals 0, 1, 2 and logical indices 0, absent, 1. Count the middle T and L spans once, from the event in detail JSON, the event line in the detail tree and the physical rows in the dump. Compare each view separately. The trailer carries no second copy. Reject assigning the spans to `items[1]`, emitting a second wire owner, inventing a value child or retaining the event after parent rollback. When permission for framing and extent is withheld, check that neither raw bytes nor their lengths escape, including via offsets of later rows. Removing detail must leave precisely two retained items under the same public projection. Keep this fragment separate from the 15 complete documents.

**Fixture scope.** Use the [NAS direction caveat](../runtime/rust-runtime.md#format-nas) when interpreting bit 28 and identifier 7. Check physical fidelity only. Neither the observed false bit nor a successful render establishes TSC applicability or protocol validity.

**Initial delivery checks.** Apply the [proposed surface](../runtime/rust-runtime.md#view-scope) first. Confirm the installed interface and stubs expose the same snapshot projections. A single render must leave a second authorized projection and independent PB export possible on a capable binding. Check omission and explicit defaults on both sides of reload. Refuse dump 1.0 and unsupported minor versions. Deny an unapproved class identically with capture off, exhausted and complete. Revoke permission between preparation and publication and on cached reuse. Compare only the approved projection across different secrets. Record the policy revision and effective ceilings in the protected test log.

<a id="projection-controls"></a>
**Mixed evidence.** Apply [view outcome order](../runtime/rust-runtime.md#view-outcomes) to a snapshot whose X, K and R suffice for both value views but lack occurrence records and raw bytes. Require records for both detail views and records plus bytes for dump. Assume authorized projections, valid evidence, no partial optional records after exhaustion and sufficient rendering and delivery resources. Each cell is a required view status. The original capture status never changes.

| Mode and capture status | Value JSON and tree | Detail JSON and tree | Dump |
|---|---|---|---|
| off / off | complete | unavailable | unavailable |
| detail / limited | complete | limited | unavailable |
| detail / complete | complete | complete | unavailable |
| wire / limited | complete | limited | limited |
| wire / complete | complete | complete | complete |

Repeat after removing a required fact from the authorized projection or supplying it through the core. Recompute requirements instead of indexing status by mode alone. Inject an inconsistent record and a missing record from a claimed complete capture. Check ViewError. Vary insufficient rendering space only after the evidence checks.

**Ownership and publication.** With wire complete, stable permissions, sufficient limits and a capable binding, compare dump, independent PB export and dump again. Inject a PB delivery failure as a second run. Require identical dump bytes, one Decode per run, stable owners and no implicit consumption. Retain the first document through export and price its overlap. Release the last dependent reference separately.

Order revocation just before and just after the [binding commit](../repository/repository-architecture.md#view-handoff). Test success, no-text statuses, a private path-bearing failure and a reportable materialization failure. Before commit require identical generic denial with no private cause or status. After commit retain that publication and check denial on the next request. Repeat with a stale principal and an unavailable authority. A caller-provided identity must never expand access. Keep the original fault in protected diagnostics only. For a future cache compare a warm 592-byte dump at a reduced allowance of 591 against cold rendering. Both must be limited. Also lower work alone, change field permissions and revoke the class. Check public equivalence or require bypass.

For the three dump bodies below, in order, exercise output allowances 591/592/593, 1193/1194/1195 and 924/925/926 bytes. Hold evidence, authorization and other capacity sufficient. Expect limited with no text, complete and complete. With no matching wire evidence and capture off expect unavailable instead. A refused class yields ViewError without exposing which evidence or capacity was missing. A later delivery fault follows the binding contract. It cannot revoke the snapshot.

**Static review of the literal blocks.** Sizes below count the exact printed bodies including JSON whitespace. These JSON sizes are fixture observations only. Recompute N from the actual serialization. Visible plus concealed counts include only the named window. The checks do not run a renderer or prove an installed artifact.

| Fixture | Visible + hidden bits | Value JSON / tree (B) | Detail JSON / tree (B) | Dump 2.0 (B) |
|---|---:|---:|---:|---:|
| NAS | 56 + 0 | 917 / 445 | 2114 / 588 | 592 |
| PFCP | 168 + 2816 | 501 / 207 | 1987 / 504 | 1194 |
| NGAP | 64 + 440 | 896 / 397 | 2319 / 608 | 925 |

**Decision.** Review JSON and trees 1.0 and dump 2.0 independently. Before freeze agree on the disclosure authority, safe denial classes, published version support and limits with #9 and #13. Retain the [limited #7, #8 and #46 findings](../profiles/README.md). Later verify renderer behavior, installed targets and actual resource bounds. PFCP and NGAP fixtures establish no protocol acceptance.

<a id="output-proof"></a>
### Can a detailed dump change the result? · #9 / #43

**Proposed obligations, no proof result.** Use the [Runtime projection](../runtime/rust-runtime.md#formatted-output) and [existing ledger](traceability/TRACEABILITY.md#output-cases). A dump can show the right value under the wrong occurrence. It can also be accurate on success yet change which error occurs first when capture runs out of space. Check these claims independently.

**Non-interference.** Fix an admitted plan, entry, stable input, authorized policy, delegate behavior, cost version and core budget. Assume bounded, disjoint optional storage and a feasible combined physical bound. Write `Run(m)` for the execution with capture mode and allowance m. Let `core` erase only optional capture steps and view status. Include the full specified outcome, exact K and required R on success, first diagnostic and rollback on failure, and the logical charge prefix, peaks and publication on both paths. For every supported configuration, including zero optional allowance, require termination and

$$
\operatorname{core}(\operatorname{Run}(m)) =
\operatorname{core}(\operatorname{Run}(\mathrm{off})).
$$

Relate equal core states at each scheduled action. A capture step must leave that relation unchanged and decrease a finite work allowance or finish. Simulate the same core transition, including denied charges, failed probes, nested rollback and recovery. Induct through root publication. Bound cleanup as well as recording. Separately establish actual allocation, stack and retained-buffer bounds on each target. Equality of elapsed time or total memory is outside this claim. A shared unbounded allocator that can starve the core violates the premise.

**Fidelity and coverage.** Independently project the committed source occurrences, X, K, R and permitted input slices under one fixed visibility policy. For a complete requested view, match every promised occurrence in both directions by parent, use, ordinal and role. Check branch, logical path, disposition, ordering, exact masked bits and local-to-root translation. Compare the three formats after projecting to their shared facts. No authorized occurrence may vanish behind an empty view. Missing detail, redaction, budget denial and renderer error follow their separate status contracts. A failed root cannot expose staged values.

**Review cases.** Compare capture off, exact fit and one unit short before, during and after recovery. Exhaust the core and view independently and together. In the [examples](../runtime/rust-runtime.md#formatted-output), swap the two PFCP parents, add the NAS-PDU origin twice, replace bit 84 by the resume point, and expose a hidden nibble via the parent hex byte. Each mutation must fail its own check even if PB values agree. Also change an editable PB after return and release its source buffer. The prior snapshot must remain valid or the view must reject the mismatched owner. These are design cases. They establish no protocol coverage, byte replay or installed-wheel result.

### When can we make a claim about the installed package?

![Figure 15 · When can we combine the two arguments?](../../assets/verification/formal/15-delivery.svg)

For each platform trace installed wheel, ABI, dependencies and generated modules to the reviewed build and loaded artifacts. Check FFI lifetime, ownership, exception translation, early rejection, resource limits and atomicity. Follow each call back to the same A4 witness and compose total representation, A5 admission, A6 equivalence and A7 progress and simulation with A4 inclusion. Repeat for each supported schema. A broken link limits the claim to the last evidenced object.

**Delivery composition · A8-COMMON-004 (to prove).** Fix the installation, platform and configuration. If the same supported witness meets A4 and the A5–A8 premises above hold, every promised call terminates safely at every supported budget. With sufficient funds Load publishes or rejects as specified, codec results belong to the corresponding allowed set and early rejections follow their entry contracts. Otherwise retain the first denial and paid prefix. Failure publishes no partial result. Map the actual call through A8 to the fixed A7 policy. A6 equivalence and A5 binding take it back to A4, where inclusion gives the protocol claim.

## How far does the evidence go?

![Figure 16 · What evidence has to be checked again?](../../assets/verification/formal/16-evidence.svg)

**How to read the evidence.** A0–A8 and the numbering rule follow #35. The ledger preserves #28, #32 and M–U1 as scoped evidence, including failures. Recheck a reused theorem against the exact premises, data model, observation and axiom inventory. A local Lean lemma, an allowlist entry or a Go test cannot close a Rust claim. Use #6 for the generic basis, #7 for actual mappings, #10 for whole-design review, #31 for implementation refinement and #34 for spelling only. The old A0–A5 labels apply only at the cited revisions.

<a id="abba-domain"></a>
### A4-NAS-007 · NAS instance audit · ABBA in Authentication Request

<details>
<summary>Figure 17 · Why check the same ABBA type in three places?</summary>

![Figure 17 · Why check the same ABBA type in three places?](../../assets/verification/formal/17-abba.svg)

</details>

**Scope.** Only this occurrence in TS 24.501 V19.6.2. Assume the remaining message, entry, parent bounds and budget meet their preconditions. Fragments start at the length octet. Zero-based octet endpoints point just past the fragment.

| Evidence | Independent finding |
|---|---|
| A0–A1 · [Table 8.2.1.1.1](https://itecspec.com/3gpp/24.501/s/8.2.1.1) and [§9.11.3.10](https://itecspec.com/3gpp/24.501/s/9.11.3.10) | Mandatory LV here. The full Type 4 IE occupies 4–257 octets. Subtract one IEI and one length octet for 2–255 value octets. This occurrence omits the IEI, so the endpoint is one plus the value length. Notes 1 and 2 call for using the received length and contents |
| A0–A1 · [§5.4.1.3.2](https://itecspec.com/3gpp/24.501/s/5.4.1.3.2) | In this release the sending network in this procedure must use `02 00 00`. That does not restrict reception to the same fragment |
| A2–A3 · [NAS 2.4.0](../../../tests/fixtures/upstream/README.md) · [occurrence](../../../tests/fixtures/upstream/NAS/schema/nas_5gmm.proto#L147-L158) · [type](../../../tests/fixtures/upstream/NAS/schema/nas_5gmm_ies.proto#L2755-L2776) · [Registry v8](../../../tests/fixtures/upstream/NAS/schema/nas_rules.proto#L24564-L24576) | The occurrence specifies mandatory LV, one length octet and 2–255 value octets. The type delegates the bytes and the rule marks a known boundary. This supports framing review only. Runtime fidelity and procedure enforcement need separate evidence |

**Directional A4 counterexamples.** On reception, `02 00 01` and `03 00 00 00` require the original two and three value octets with local endpoints 3 and 4 respectively. Changing the receive maximum to 2 loses the latter. Zeroing a nonzero value violates the outcome constraint even with an unchanged success domain. If the parent ends after `03 00 00`, the value is incomplete. Normal reception no longer applies and no byte may be borrowed. Check the precise diagnostic separately under applicable error rules.

**Limits.** Static comparison supports the framing and length range here. TS 33.501 content interpretation, whole-message disposition and execution remain unproved. A claim of procedural send conformance requires identifying and verifying the layer enforcing the constant. The generic Codec's ability to encode that value alone cannot close this obligation.

### Finite checks from the earlier review

The small examples below test whether the proposed criteria detect mistakes. A passing count is not a proof about every message.

**Finite counterexample check.** Take three observations `success A, success B, rejection`. There are seven nonempty permission sets. Each of two ordered representation slots is absent or carries one of eight outcome subsets. An empty subset represents a present input with no derivation. Classify by the first failed condition of §5.5. Of 567 combinations, 7 lack representation, 119 have an empty outcome set, 324 have unauthorized outcomes and 117 pass. All passing cases satisfy the four-set inclusions in §5.5. In 24 other cases all four sets coincide despite unauthorized outcomes, such as returning B when A was prescribed. This enumeration tests only those finite criteria. Mapping fidelity, real protocols and implementations remain separate obligations.

**Choice.** Take three outcomes A, B and C. Each source and plan set ranges over seven nonempty subsets. Fix one input and sufficient budget. Abstract policy and Rust each return one of three results. Classify 7 × 7 × 3 × 3 = 441 cases by first failure.

| Check | Cases | Interpretation |
|---|---:|---|
| Different source and plan sets | 378 | In 36 cases both executions return the same shared member, concealing the defect in an output comparison |
| Policy result outside plan | 27 | Compilation equivalence alone cannot validate policy |
| Rust differs from bound policy | 24 | In 12 cases the Rust result still belongs to the plan set |
| All three pass | 12 | Nine have multiple allowed results and fail the old per-result reachability obligation |

**Budget.** Two precharges cost 1–4 units each, giving 16 schedules. Compare ordered pairs under initial budgets 0–8. Observe completion or the first denied step and the amount charged. Of 256 pairs, 16 coincide throughout, 28 have equal totals but differ observably and 212 have unequal totals. Observations differ in 1,528 of 2,304 comparisons. At budget 1, schedules (1,2) and (2,1) deny steps two and one, with prior charges 1 and 0 respectively.

These enumerations isolate choice and cost separately. They do not cover real code, all inputs, multidimensional composition, delegation or concurrency. Also review exact fit, one unit short, simultaneous deficits, static faults before precharge, charging after recovery, unavailable platform budgets and rollback.

- Two candidates independently pass or fail forward and reverse checks. Each passing set has four possibilities, giving 16 pairs. Separate existential tests accept nine pairs. A common witness exists for seven. In the other two, different candidates cover opposite directions.
- Fix sufficient budget. For valid and mandatory-rejection inputs enumerate the eight subsets of equivalent plan, incorrect plan and prescribed rejection. The three previous §2.5 formulas alone accept six cases. The new conditions admit two. The four differences are simultaneous success and rejection for a valid source and three ways a rejected source can also publish plans.

## Proof diagrams with ledger references

Figures 00–18 come from the Jiesheng Codec Proof Atlas. The embedded versions use the current terminology. Their numbers locate diagrams only. Expand the following graphs for the corresponding obligation IDs. The overview and delivery diagrams show how evidence flows. The A1 diagram also shows open questions. Only the two diagrams marked “selected direct dependencies” use arrows strictly as ledger edges. Read the [ledger](traceability/TRACEABILITY.md#assurance-map) for all prerequisites.

<details>
<summary>A0–A8 · Overview</summary>

```mermaid
flowchart TD
 H["A0-NAS-001 · Human review"] --> P["A1-NAS-001 · Protocol relation"]
 S["A2-COMMON-001 · Declaration"] --> C["A3-COMMON-001 · Source composition"]
 P --> W["A4-COMMON-006 · One witness"]
 C --> W
 S --> L["A5-COMMON-001 · Admission"]
 C --> E["A6-COMMON-001 · Equivalence"]
 C --> L
 L --> E
 E --> R["A7-COMMON-003 · Rust simulation"]
 R --> D["A8-COMMON-004 · Delivered claim"]
 W --> D
```

</details>

<details>
<summary>A1 · Check the rules</summary>

```mermaid
flowchart LR
 A["A0-COMMON-001 · Reviewed clauses"] --> B["A1-COMMON-001 · Guards and complement"]
 B --> C["A1-COMMON-002 · Joint outcome"]
 C --> D["A1-COMMON-003 · Uniform strategy"]
 B --> X["Open gap or conflict"]
 C --> X
 D --> X
```

</details>

<details>
<summary>A3 · Combine the contracts · selected direct dependencies</summary>

```mermaid
flowchart TD
 P["A3-COMMON-002 · Primitive"] --> F["A3-COMMON-003 · Frame"]
 F --> T["A3-COMMON-004 · Continuation"]
 R["A3-COMMON-008 · Repeat rank"] --> G["A3-COMMON-009 · Recovery"]
 T --> C["A3-COMMON-001 · Root contract"]
 G --> C
 B["A3-COMMON-012 · Paid prefix"] --> C
```

</details>

<details>
<summary>A4 · Reconstruct the claim · selected direct dependencies</summary>

```mermaid
flowchart TD
 A["A1-COMMON-001 · Guard coverage"] --> G["A4-COMMON-003 · Generation"]
 B["A3-COMMON-001 · All exits"] --> G
 M["A3-COMMON-014 · Causal order"] --> G
 G --> R["A4-COMMON-005 · Reconstruct"]
 D["A4-COMMON-004 · Split"] --> R
 P["A1-COMMON-003 · Realizability"] --> R
 T["A4-COMMON-010 · Sufficient budget"] --> R
 I["A4-COMMON-011 · Root entry"] --> R
 W["A2-COMMON-002 · Faithful spelling"] --> E
 V["A4-COMMON-002 · Reverse"] --> R
 R --> E["A4-COMMON-006 · One witness"]
```

</details>

<details>
<summary>A5–A8 · Follow the build</summary>

```mermaid
flowchart LR
 G["A5-COMMON-002 · Generator"] --> L["A5-COMMON-003 · Reader"]
 L --> A["A5-COMMON-001 · Load"]
 A --> I["A6-COMMON-001 · Source ↔ IR"]
 I --> P["A6-COMMON-002 · IR ↔ Plan"]
 P --> S["A7-COMMON-003 · Fixed policy"]
 S --> F["A8-COMMON-002 · FFI"]
 F --> M["A8-COMMON-005 · Actual mapping"]
 M --> W["A8-COMMON-004 · Installed calls"]
 K["A8-COMMON-003 · Build evidence"] --> W
```

</details>

## Proof and implementation-design boundary

This proof plan grants no implementation authority. Follow the [generic design index](../architecture/README.md), repository instructions and the Owner’s explicit decisions.

**Design.** Develop the Language, independent semantics, Rust design and feature-level obligations in parallel under shared IDs. Neither code nor a proof model may silently settle a specification ambiguity.

<a id="proof-start"></a>
**Formal proof by layer.** [Owner decision #55](https://github.com/odango-chan/jiesheng-codec/issues/55) supersedes the blanket wait for complete engineering acceptance. A stable semantic scope and an explicit proof mandate allow a layer to start. This change separates the risk of a changing implementation from the risk of changing a frozen declaration.

- **Active.** [#10 A](https://github.com/odango-chan/jiesheng-codec/issues/10) fixes Language V1 at [32435381](https://github.com/odango-chan/jiesheng-codec/commit/324353811ead75630206fa61f230cd9049f1f6ea). The #55 Codex Goal authorizes the four A2 and eighteen A3 rows in the [ledger](traceability/TRACEABILITY.md#assurance-map), starting with the [six Phase 1 obligations](traceability/TRACEABILITY.md#lean-phase-one). Retain the restricted interfaces of A3-COMMON-018. Only close a row after every attached obligation and independent review. Their authorization is independent of #10 B and #59. Use independent Encode and Decode observations and keep any conditional inverse separate. Trace a reproducible semantic conflict through #10 change control.
- **Separate scopes.** A1 needs a fixed independent protocol specification. For A4 instances also pin the declaration, support domain and projections. For A5/A6 bind each claim to its actual extraction or transformation boundary. A7/A8 require the corresponding implementation, configuration and delivery artifacts. #55 grants no new work in these layers. #38 is a publication review. #44 and #54 supply no premises for this phase.
- **Other early work.** Experiments outside an accepted scope still need explicit approval and the label **PROTOTYPE — NOT CONTRACT**. No experiment sets the normative semantics.

**Evidence.** Match source definitions, hypotheses, direction, observations, failure domain and dependencies before reuse. Rebuild selected declarations from source. Audit every named result for transitive axioms, allowing only `propext`, `Classical.choice` and `Quot.sound`. Reject placeholders. Attach the commit and run to the review. A kernel result covers the Lean statement under its premises. Keep the parent row open until its full domain and attached cases are covered and the correspondence has been reviewed. Recheck affected proofs after a premise changes. Keep both editions of the next publication aligned on the verified revision and outstanding claims.

**Production.** Even a small production slice requires reconciliation of the complete generic design, independent review, explicit Owner acceptance and explicit authorization to implement. Lean completion is optional for design acceptance. Acceptance alone proves neither T0–T8 nor Rust refinement.
