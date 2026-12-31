# Publication instructions

Use the root and docs instructions. Read the assignment, accepted topic scope and [engineering register](../engineering/README.md). Verify the actual decision and exact commit before starting. Issues #37 and #40–42 retain their individual criteria. Keep #38 in its existing branch layout until its report, overview, templates, links and build job can be integrated together. Do not copy a draft here.

## Source and edition structure

Use one directory per work, such as schema-guide, language-design, nas-schema, formal-verification, runtime-design or python-guide. Create it when writing starts. Maintain main.en.tex and main.zh-CN.tex, separate en/ and zh-CN/ chapters, shared figure and table sources, bibliography and an edition README. Use the agreed version of the common brand templates. Record the build command, pinned input revisions, toolchain, fonts and review results. Keep temporary build files out of Git. Link both reviewed PDFs and source revision from the catalogue on release.

Write for the reader's question. Start with the problem, scope, assumptions, symbols and a worked example. Develop the argument in reading order. The full reasoning must be understandable from the edition itself without opening GitHub or relying on engineering shorthand. Use appendices for large matrices. Each language must stand alone.

## Required treatment of alternatives

For every material design choice in scope, include the following in both editions. A comparison table, recommendation or source link alone is insufficient.

1. Define the decision, baseline, available information and acceptance criteria. Explain why the alternatives were plausible.
2. Describe each candidate's representation, data flow, algorithms, ownership, error handling and domain where relevant. Walk through the same concrete case for each candidate. Explain how each behaves at the boundary.
3. State the common denominator, units, sample selection, exclusions and formulas. Give intermediate calculations and reproducible source tables. Separate static estimates, measured results, bounded tests, human rulings and proof status.
4. Present the strongest competing option, its advantage and the decisive counterexample or measured cost. Explain why an option was selected, restricted, deferred or rejected. Preserve negative results, uncertainty, fallback and conditions for reopening. Never promote a proposal to acceptance.
5. Explain changes between versions and identify the ruling that superseded each materially different historical result. Preserve distinct alternatives when labels are reused.

For #42, preserve the first independent reading of the protocol for each batch before consulting the corresponding declarations, earlier decisions or study results. Only then consult the [edition source map](../engineering/decisions/edition-sources.md) for that batch. For other assignments use the map when reconstructing alternatives. Keep schedule, storage, reconstruction and syntax alternatives separate. For example, use the [four storage alternatives](../engineering/decisions/profileplan.md) with the [full study](../engineering/archive/through-m/audit-30.md). Derive all four rows. Explain ABBA binding differences, the cost of typed keys and unsafe inlining. Separately evaluate scheduling and execution costs. For receiver changes, follow [P–Q](../engineering/archive/m-u1/p-q.md) through [Q–R](../engineering/archive/m-u1/q-r.md) and the accepted scope. Include the rejected inputs, observable error order and procedure boundary.

## Review and corrections

Maintain a chapter-level source map with columns for English section, Chinese section, decision and alternatives, owner at commit, evidence rows or counterexample, assumptions, ruling and open limits. Map every material alternative to both texts. Use the original-language sources when histories differ. Do not discard unique evidence from an old translation.

Verify quantities, formulas, diagrams, examples, citations and proof statuses across languages. Build both PDFs. Review page layout, figure legibility and references. Record the checks actually run. A technical discrepancy goes back to the engineering owner with a minimal counterexample. Hold the affected claim pending disposition. Publish a revision with its own baseline and change note when resolved. Never silently rewrite an older edition.
