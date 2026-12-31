#!/usr/bin/env python3
"""Reproducible arithmetic checks for the QC-04 list/tail boundary.

These checks cover only the parameterized boundary arithmetic and the stated
counterexamples.  They do not establish protocol reachability, an A0 finding,
or any A4 conformance result.
"""

from __future__ import annotations

from dataclasses import dataclass
import sys


PREFIX_BASE = 4
OPCODE5_PREFIX = 3  # two-byte length field ends at offset 3


@dataclass(frozen=True)
class Case:
    L: int
    n: int
    t: int = 1
    label: str = ""

    def p(self, i: int) -> int:
        return PREFIX_BASE + i

    def r(self, i: int) -> int:
        return (self.n - i) + self.t

    def bound_sum(self, i: int) -> int:
        return self.p(i) + self.r(i)

    def body_end(self) -> int:
        return OPCODE5_PREFIX + self.L

    def residual(self) -> int:
        """Actual body bytes left after the n-item list."""
        return self.L - 1 - self.n

    def space_bound(self) -> bool:
        return self.n <= self.L - 2

    def exact_one_tail(self) -> bool:
        return self.residual() == 1


def check(condition: bool, message: str) -> None:
    if not condition:
        raise AssertionError(message)
    print(f"PASS  {message}")


def show(case: Case) -> None:
    print(f"\nCASE  L={case.L}, n={case.n}, t={case.t}  {case.label}")
    for i in range(case.n + 1):
        print(
            f"  i={i}: p_i={case.p(i)}, r_i={case.r(i)}, "
            f"p_i+r_i={case.bound_sum(i)}, body_end={case.body_end()}"
        )
    print(
        f"  R=L-1-n={case.residual()}, "
        f"n<=L-2={case.space_bound()}, R==1={case.exact_one_tail()}"
    )


def main() -> int:
    print("COMMAND: python3 docs/verification/formal/report/checks/check_qc04.py")
    print(f"ENVIRONMENT: Python {sys.version.split()[0]} on {sys.platform}")
    print("SCOPE: arithmetic and branch instances only; no protocol conformance proof")

    # 1. The two counterexamples to writing r_i = 1 for every prefix.
    c31 = Case(3, 1, label="QC-04; R=1")
    show(c31)
    check(c31.r(0) == 2 and c31.r(1) == 1, "(L,n)=(3,1): r_0=2 and r_1=1")
    check(c31.bound_sum(0) == 6 and c31.bound_sum(1) == 6, "(3,1): both prefix sums equal body end 6")
    check(c31.residual() == 1 and c31.exact_one_tail(), "(3,1): R=1 and L=n+2")
    check(c31.r(0) != 1, "(3,1): old r_i=1 counterexample at i=0")

    c42 = Case(4, 2, label="n=L-2 boundary; r_1=2 catches the old constant-1 formula")
    show(c42)
    check(c42.r(0) == 3 and c42.r(1) == 2 and c42.r(2) == 1, "(4,2): r_0=3, r_1=2, r_2=1")
    check(c42.bound_sum(1) == 7 and c42.body_end() == 7, "(4,2): i=1 gives 5+2=7 at body end")
    check(c42.residual() == 1, "(4,2): R=1")
    check(c42.r(1) != 1, "(4,2): old r_i=1 counterexample at i=1")

    # 2. Enough space does not imply exactly one tail byte.
    c41 = Case(4, 1, label="space holds, but actual remainder is two bytes")
    show(c41)
    check(c41.space_bound() and c41.residual() == 2, "(4,1): n<=L-2 holds while R=2")
    check(not c41.exact_one_tail(), "(4,1): R==1 fails; extra tail byte is not disposed of by the inequality")
    check(c41.bound_sum(0) == 6 and c41.bound_sum(1) == 6, "(4,1): prefix sums are 6<=7")
    check(c41.body_end() == 7, "(4,1): body end is 7, leaving offsets 5 and 6 after the list")

    # 3. Insufficient space: rejection is required before an out-of-bounds read.
    for case in (
        Case(2, 1, label="insufficient list+tail space"),
        Case(1, 0, label="no room even for the required tail byte"),
    ):
        show(case)
        check(not case.space_bound(), f"({case.L},{case.n}): n<=L-2 fails")
        check(case.bound_sum(0) > case.body_end(), f"({case.L},{case.n}): p_0+r_0 exceeds body end")

    # 4. Zero count and arithmetic upper domain boundaries.
    c20 = Case(2, 0, label="zero count, exact one tail byte arithmetically")
    show(c20)
    check(c20.r(0) == 1 and c20.residual() == 1, "(2,0): zero items, R=1")
    c30 = Case(3, 0, label="zero count, two tail bytes")
    show(c30)
    check(c30.space_bound() and c30.residual() == 2, "(3,0): space holds, R=2")
    c1715 = Case(17, 15, label="number-field count upper boundary, R=1")
    show(c1715)
    check(0 <= c1715.n <= 15 and c1715.n == c1715.L - 2, "(17,15): n=15, n=L-2")
    check(c1715.residual() == 1, "(17,15): R=1")

    # 5. Exhaustive arithmetic check over the count width and a finite L sample.
    #    This checks equivalence of the formulas, not protocol reachability.
    checked = 0
    for n in range(0, 16):
        for L in range(1, 49):
            c = Case(L, n)
            expected_space = (n + 5 <= 3 + L)
            actual_space = all(c.bound_sum(i) <= c.body_end() for i in range(n + 1))
            if expected_space != actual_space:
                raise AssertionError(f"space mismatch at L={L}, n={n}")
            if actual_space != c.space_bound():
                raise AssertionError(f"n<=L-2 mismatch at L={L}, n={n}")
            if actual_space != (c.residual() >= 1):
                raise AssertionError(f"R>=1 mismatch at L={L}, n={n}")
            if c.exact_one_tail() != (L == n + 2):
                raise AssertionError(f"R=1 mismatch at L={L}, n={n}")
            # For all i the expression simplifies to n+5 <= 3+L.
            for i in range(n + 1):
                if c.bound_sum(i) != n + 5:
                    raise AssertionError(f"p_i+r_i mismatch at L={L}, n={n}, i={i}")
            checked += 1
    print(
        f"\nPASS  exhaustive arithmetic over 0<=n<=15, 1<=L<=48: "
        f"{checked} (L,n) pairs; p_i+r_i=n+5 and the stated equivalences hold"
    )

    print("\nSCOPE  Arithmetic/branch instances only.")
    print("SCOPE  Protocol reachability, A0 tail premises, A1 Allow and A4 conformance are not tested.")
    print("SCOPE  Zero-count and upper-bound cases are arithmetic examples unless separately established.")
    print("RESULT: PASS")
    print("EXIT: 0")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
