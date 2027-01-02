import Continuation

namespace ContinuationContract
open Funding Prefixes

/- EX-P4 abstraction at the funding-program interface. Two programs
   with the same declared events, charges and terminal result remain
   indistinguishable after application of any continuation stack, for
   every limit and starting book, including the budget-prefix admission
   condition. -/
theorem compatible_continuation {A D : Type}
    (p q : Funding.Program A D)
    (ks : List (Except D A → Funding.Program A D))
    (eq : Funding.reference p = Funding.reference q)
    (lim : Budget.Vector) (s : Budget.Book) :
    Funding.reference (Continuation.stack ks p) =
      Funding.reference (Continuation.stack ks q) ∧
    Funding.actual lim s (Continuation.stack ks p) =
      Funding.actual lim s (Continuation.stack ks q) ∧
    ((∀ d, Prefixes.required s
        (Funding.reference (Continuation.stack ks p)).1 d ≤ lim d) ↔
      (∀ d, Prefixes.required s
        (Funding.reference (Continuation.stack ks q)).1 d ≤ lim d)) := by
  obtain ⟨href,hact⟩ := Continuation.substitute p q ks eq lim s
  exact ⟨href,hact,by rw [href]⟩

end ContinuationContract
