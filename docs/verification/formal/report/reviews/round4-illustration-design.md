# Round-4 independent review — technical illustration and presentation design

**Reviewer role.** Technical illustration and professional presentation designer. The reviewer did not participate in drafting. Reviewed both final PDFs (30 shared figures), the one-page 16:9 overview PDF, the overview PPTX rendered through LibreOffice Impress, and the speaker notes/mapping.

## Initial findings and disposition

### P1

1. **Figure 12 bottom track annotation collided with tick labels.** Moved the wrong-track annotation down (y=23 mm), clear of ticks at y=30 mm; re-rendered in both languages.
2. **Figure 15 had residual clipping and untranslated English math labels.** Reworked the macro: byte axis and `(L,n)` plane separated; body-end label placed on its own line; English labels for remaining items/required bytes added; bounds `n<=15`, `L<=65535` stated in §7.1.
3. **Figure 27 plot labels collided; English result tuple remained Chinese.** Moved `Q=(5,5)` to a clear upper-left legend, x-axis title below ticks, denial label off the right edge; site/dimension lines translated via `\JSL`; re-rendered.
4. **Figure typography: small annotations.** The main body remains 10.5 pt; most figure annotations are at the report's existing 7.5–9 pt scale. No global geometry-breaking enlargement was made. The reviewer's final pass found no remaining clipping/overlap; the smallest annotations remain a planned readability tradeoff rather than a blocking defect.
5. **Overview was dense.** Simplified to three bullets per zone, body type ~11.4 pt in the PDF (11.2 pt in PPTX), larger headings/rails/status; C1 now includes “complete partition → universal/parameterised leaves → Split reconstruction”. Title and status footer updated.

### P2

- **Figure 6 orphan `11`:** now boxed as outside both rules.
- **Figure 7 colour-only legend:** changed to token-based labels (`uint32`, field number, `BITS=3`) and a wire-window label.
- **Figure 17 misleading left arrow:** removed; only the existential witness arrow points to `S*`.
- **Figure 19 sibling leaves/QC box:** gap restored, QC box moved down; acceptance branches leave only from the “space fits” guard.
- **Figure 22 sample label:** moved above the short bar.
- **Figure 30 colour-only NAS series:** NAS bars now use hatching plus legend.
- **PPTX fidelity:** native 60 shapes, no pictures; text flows without overlap in LibreOffice; notes embedded. Math is flat editable text with Unicode subscripts where available; no PowerPoint equation objects. Non-blocking limitation.

### P3

Figure 25/29 layout choices and smaller secondary labels are noted as non-blocking polish items.

## Final re-review

The reviewer re-rendered the rebuilt PDFs and PPTX and reported: **no remaining P0/P1/P2 blockers**. Figures 12, 15, 27 and the listed repaired figures render cleanly; the overview has no overlaps/clipping; the PPTX is native/editable, 60 shapes, no pictures, and all rendered bullet text fits the cards and composition strips.
