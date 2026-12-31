# Independent bilingual consistency review

Date: 2026-12-31

Reviewer: fresh-context AI subagent; no repository files modified.

Scope: branch `publication/schema-guide-20261231` at HEAD `08f4542` plus the working-tree edits visible at 22:42 CST. This is an **independent AI review, not an external human review**. The reviewer noted that files were still being edited during its pass; dispositions below were applied by the primary author after the review.

## Findings and dispositions

### High priority

1. **Shared figures called PB field numbers “tags”.** `auth-stack.tex` labelled ABBA/RAND with “tag 7/8” and `abba-sites.tex` labelled the three sites “tag 7/8/13”; this contradicts the book's own rule that ABBA has no IEI at the mandatory site and that 0x21/0x38 are wire tags/IEIs. **Fixed.** The specification panel now omits PB field numbers, and all site labels say `field 7/8/13`. The residual “tag 9/10” in the AUTN/EAP panel was also removed. A search of both rebuilt books finds no “tag 7/8/9/10/13”.
2. **Speaker notes contradicted the four-octet header.** They said “前八个位组是头”. **Fixed** to “前四个八位组是消息头”.
3. **Chinese “消息类型” used for a message-typed field.** The English correctly said “message field”, while Chinese chapter 5, Exercise 1's answer and the speaker notes said “消息类型”. **Fixed** to “message 类型的字段/消息型字段/子消息字段”; English exercise wording now says “message field”.
4. **#54 final candidate `d81f0d28` missing from the overview and embedded notes.** **Fixed.** The slide's top baseline now shows `Language V1 32435381` and `#54 d81f0d28 → 7a735ab`; the boundary card and speaker notes carry the candidate SHA as well.
5. **Missing/stale package items.** At review time `README.md` under this directory, the trial record, the overview PDF and the source tarball were absent, and `out/` PDFs predated the last edits. **Resolved in the final package.** README and all review records are present; the final CI run rebuilds both PDFs, generates the overview PDF and source tarball, and copies the artifacts into `out/`. The embedded PPTX notes were regenerated after the notes were corrected.

### Medium/minor

- Chinese chapter 5 “两个方向都是双向的” was replaced with “两个方向都是双向蕴含（iff）”.
- Chinese chapter 8 “公开标量状态” was corrected to “显式标量状态”.
- Chinese chapter 4 “前三个八位组位” was corrected to “操作八位组的高三位”.
- The keyword table's `value_min/value_max…` description was changed from “下界” to “值域与上下界”.
- Untranslated “body” and “Claims” in Chinese chapter 8 became “值体” and “已接受主张”.
- The three ambiguous `observed-output.txt` references in chapter 7 now use their full repository-relative paths.

## Verified as consistent

- Chapter order, eight main chapters, appendices A–D, figure set, table numbering and cross-references align; the LaTeX logs were already free of undefined references at the review revision.
- The 7-byte baseline / 24-byte RAND case agrees across both languages, the shared figures, the slide, notes and source outputs after the Chapter 2 RAND value-offset correction.
- Both editions use the same final presence classification: 691 = 638+53, 406 = 198+98+7+103, 11 Checked-derived values still explicit, and 638/459 identified as superseded. Both state that 691 observable pairs are not 691 required caller assignments.
- The pinned SHAs resolve; both editions keep production Runtime, descriptor reader, wheel/IDE delivery and procedure conformance outside this edition.
- The PPTX is one 16:9 slide and uses the same 7/24-byte case and 691/406 classification as the books.

## Remaining limits

This review is limited to one AI pass on text and sources. It did not check every rendered page visually, did not read the full formal-proof corpus, and is not an Owner or external-native-speaker review. A final post-edit text check was run by the primary author (search for removed artifacts, LaTeX build, no overfull boxes, searchable PDFs); a second independent pass was not commissioned.
