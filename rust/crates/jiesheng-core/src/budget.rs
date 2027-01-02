//! Checked, atomic accounting for the eight frozen resource dimensions.
//!
//! `Budget` keeps five distinct quantities: configured limits, cumulative
//! usage, outstanding holds, current live occupancy and historical high-water
//! marks. Cumulative usage and high-water marks never decrease. Holds, live
//! occupancy and unused reservations can be released.
//!
//! An action first checks its complete demand and reserves it with
//! [`Budget::precharge`]. The caller then performs the protected effect and
//! converts the reservation into actual usage with [`Budget::settle`], or
//! returns it untouched with [`Budget::release`]. Current occupancy acquired
//! through settlement is lowered with [`Budget::release_live`]. A reservation
//! dropped without settlement or release deliberately keeps its hold: failure
//! recovery must be explicit and must not depend on a destructor.

/// The eight dimensions in the frozen refusal order.
pub const DIMENSION_COUNT: usize = 8;

/// Resource dimensions, ordered by `semantic-contracts.md` section 7.1.
#[derive(Clone, Copy, Debug, Eq, PartialEq, Hash)]
pub enum Dimension {
    DescriptorBytesScanned,
    InputOctetsConsumed,
    OutputOctetsWritten,
    MaxNestingDepth,
    RepeatInstances,
    EvaluationSteps,
    CumulativeAllocatedBytes,
    PeakLiveBytes,
}

impl Dimension {
    /// The frozen order used to choose the first deficient dimension.
    pub const ALL: [Self; DIMENSION_COUNT] = [
        Self::DescriptorBytesScanned,
        Self::InputOctetsConsumed,
        Self::OutputOctetsWritten,
        Self::MaxNestingDepth,
        Self::RepeatInstances,
        Self::EvaluationSteps,
        Self::CumulativeAllocatedBytes,
        Self::PeakLiveBytes,
    ];

    pub const fn index(self) -> usize {
        self as usize
    }

    /// Dimensions whose limit applies to a peak rather than a cumulative sum.
    pub const fn is_peak(self) -> bool {
        matches!(self, Self::MaxNestingDepth | Self::PeakLiveBytes)
    }

    /// Stable ledger name.
    pub const fn name(self) -> &'static str {
        match self {
            Self::DescriptorBytesScanned => "descriptor_bytes_scanned",
            Self::InputOctetsConsumed => "input_octets_consumed",
            Self::OutputOctetsWritten => "output_octets_written",
            Self::MaxNestingDepth => "max_nesting_depth",
            Self::RepeatInstances => "repeat_instances",
            Self::EvaluationSteps => "evaluation_steps",
            Self::CumulativeAllocatedBytes => "cumulative_allocated_bytes",
            Self::PeakLiveBytes => "peak_live_bytes",
        }
    }
}

macro_rules! ledger_counter {
    ($(#[$meta:meta])* $name:ident) => {
        $(#[$meta])*
        #[derive(Clone, Copy, Debug, Eq, PartialEq)]
        pub struct $name {
            values: [u64; DIMENSION_COUNT],
        }

        impl $name {
            pub const ZERO: Self = Self {
                values: [0; DIMENSION_COUNT],
            };

            /// Construct an explicit counter vector, in `Dimension::ALL` order.
            pub const fn new(values: [u64; DIMENSION_COUNT]) -> Self {
                Self { values }
            }

            pub fn get(&self, dimension: Dimension) -> u64 {
                self.values[dimension.index()]
            }

            pub const fn values(&self) -> &[u64; DIMENSION_COUNT] {
                &self.values
            }
        }

        impl Default for $name {
            fn default() -> Self {
                Self::ZERO
            }
        }
    };
}

ledger_counter!(
    /// Configured maximum for each dimension. A zero limit admits only zero
    /// demand.
    Limits
);
ledger_counter!(
    /// Cumulative usage. Peak dimensions remain zero in this vector; their
    /// attained values live in `HighWater`.
    Usage
);
ledger_counter!(
    /// Capacity reserved by an admitted action but not yet settled or released.
    Holds
);
ledger_counter!(
    /// Occupancy that exists right now and will be released at a scope exit.
    /// Only peak dimensions use this vector.
    Live
);
ledger_counter!(
    /// Historical peak. Only peak dimensions use this vector; it never
    /// decreases, including on failure or unwind.
    HighWater
);

impl Limits {
    /// Set one dimension, returning the updated limits.
    pub const fn with(mut self, dimension: Dimension, value: u64) -> Self {
        self.values[dimension.index()] = value;
        self
    }

    /// Set one dimension in place.
    pub fn set(&mut self, dimension: Dimension, value: u64) {
        self.values[dimension.index()] = value;
    }
}

/// A complete increment vector for one atomic event. Omitted dimensions are
/// zero. Explicit demands are for accounting tests and for the small fixed
/// demands constructed at each scheduled action; they do not bypass the
/// event's own reference schedule.
#[derive(Clone, Copy, Debug, Default, Eq, PartialEq)]
pub struct Demand {
    need: [u64; DIMENSION_COUNT],
}

impl Demand {
    pub const ZERO: Self = Self {
        need: [0; DIMENSION_COUNT],
    };

    pub const fn zero() -> Self {
        Self::ZERO
    }

    pub const fn get(self, dimension: Dimension) -> u64 {
        self.need[dimension.index()]
    }

    /// Add `amount` to one component with checked arithmetic. The returned
    /// dimension identifies the component that overflowed.
    pub fn add(self, dimension: Dimension, amount: u64) -> Result<Self, Dimension> {
        let mut next = self;
        next.need[dimension.index()] = self.need[dimension.index()]
            .checked_add(amount)
            .ok_or(dimension)?;
        Ok(next)
    }

    /// Combine two demands componentwise with checked arithmetic.
    pub fn combine(self, other: Self) -> Result<Self, Dimension> {
        let mut next = self;
        for dimension in Dimension::ALL {
            next.need[dimension.index()] = self.need[dimension.index()]
                .checked_add(other.need[dimension.index()])
                .ok_or(dimension)?;
        }
        Ok(next)
    }
}

/// The complete result of a refused precharge.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum BudgetFailure {
    /// The action is unaffordable. This is the first dimension in the frozen
    /// order whose remaining capacity is smaller than its demand.
    Exhausted(Dimension),
    /// The ledger itself is inconsistent, such as a settled amount exceeding
    /// its reservation or a live release exceeding current occupancy. Callers
    /// map this to `InternalInvariantViolation`, never to a resource denial.
    Invariant(Dimension),
}

impl BudgetFailure {
    pub const fn dimension(self) -> Dimension {
        match self {
            Self::Exhausted(dimension) | Self::Invariant(dimension) => dimension,
        }
    }

    pub const fn is_exhausted(self) -> bool {
        matches!(self, Self::Exhausted(_))
    }
}

/// An admitted hold. Consuming the value on settlement or release prevents
/// accidental reuse. Dropping it does not release the hold.
#[derive(Debug, Eq, PartialEq)]
pub struct Reservation {
    demand: Demand,
}

impl Reservation {
    pub const fn demand(&self) -> Demand {
        self.demand
    }
}

/// The five ledgers of one call, generation or isolated arithmetic case.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct Budget {
    limits: Limits,
    usage: Usage,
    holds: Holds,
    live: Live,
    high: HighWater,
}

/// The reversible part of a budget. Rollback restores outstanding holds and
/// current live occupancy; cumulative usage and historical peaks persist.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub struct BudgetCheckpoint {
    holds: Holds,
    live: Live,
}

impl BudgetCheckpoint {
    pub const fn holds(&self) -> Holds {
        self.holds
    }

    pub const fn live(&self) -> Live {
        self.live
    }
}

impl Budget {
    pub const fn new(limits: Limits) -> Self {
        Self {
            limits,
            usage: Usage::ZERO,
            holds: Holds::ZERO,
            live: Live::ZERO,
            high: HighWater::ZERO,
        }
    }

    pub const fn limits(&self) -> Limits {
        self.limits
    }

    pub const fn usage(&self) -> Usage {
        self.usage
    }

    pub const fn holds(&self) -> Holds {
        self.holds
    }

    pub const fn live(&self) -> Live {
        self.live
    }

    pub const fn high_water(&self) -> HighWater {
        self.high
    }

    /// Capture the reversible holds and live occupancy. Usage and high-water
    /// marks are deliberately not part of the checkpoint.
    pub const fn checkpoint(&self) -> BudgetCheckpoint {
        BudgetCheckpoint {
            holds: self.holds,
            live: self.live,
        }
    }

    /// Restore the reversible holds and live occupancy. Cumulative usage and
    /// attained peaks are preserved. The checkpoint must come from this same
    /// ledger; restoring cannot invalidate a limit because the recorded state
    /// was previously admitted.
    pub fn restore(&mut self, checkpoint: BudgetCheckpoint) {
        self.holds = checkpoint.holds;
        self.live = checkpoint.live;
    }

    /// Check all eight dimensions before mutating anything, then reserve the
    /// complete demand. On refusal no held, used, live or peak component
    /// changes.
    ///
    /// Cumulative dimensions compare `usage + holds + demand`. Peak dimensions
    /// compare `max(high, live + holds + demand)`. Every comparison uses
    /// subtraction against the limit, so a legal limit at `u64::MAX` cannot
    /// overflow. A broken ledger invariant is reported separately.
    pub fn precharge(&mut self, demand: Demand) -> Result<Reservation, BudgetFailure> {
        for dimension in Dimension::ALL {
            let limit = self.limits.get(dimension);
            let delta = demand.get(dimension);
            if dimension.is_peak() {
                let high = self.high.get(dimension);
                if high > limit {
                    return Err(BudgetFailure::Invariant(dimension));
                }
                let base = self
                    .live
                    .get(dimension)
                    .checked_add(self.holds.get(dimension))
                    .ok_or(BudgetFailure::Invariant(dimension))?;
                // `high <= limit` above, so only live + holds + delta can
                // exceed the limit. Subtract first to avoid summing to more
                // than u64::MAX when delta is unaffordable.
                if base > limit {
                    return Err(BudgetFailure::Invariant(dimension));
                }
                if delta > limit - base {
                    return Err(BudgetFailure::Exhausted(dimension));
                }
            } else {
                let used = self.usage.get(dimension);
                if used > limit {
                    return Err(BudgetFailure::Invariant(dimension));
                }
                let remaining = limit - used;
                let held = self.holds.get(dimension);
                if held > remaining {
                    return Err(BudgetFailure::Invariant(dimension));
                }
                if delta > remaining - held {
                    return Err(BudgetFailure::Exhausted(dimension));
                }
            }
        }

        // Every new value already fits within its limit, so this loop cannot
        // fail. It still computes into a copy and publishes only at the end.
        let mut next = self.holds;
        for dimension in Dimension::ALL {
            let held = self.holds.get(dimension);
            let sum = held
                .checked_add(demand.get(dimension))
                .ok_or(BudgetFailure::Invariant(dimension))?;
            next.values[dimension.index()] = sum;
        }
        self.holds = next;
        Ok(Reservation { demand })
    }

    /// Convert a reservation into actual usage. Unused capacity is released.
    /// Cumulative dimensions add to usage; peak dimensions add to current live
    /// occupancy and raise the high-water mark. The caller lowers a peak's live
    /// occupancy with [`Budget::release_live`] when its scope ends.
    ///
    /// `actual` must not exceed the reservation on any dimension.
    pub fn settle(
        &mut self,
        reservation: Reservation,
        actual: Demand,
    ) -> Result<(), BudgetFailure> {
        let mut next_usage = self.usage;
        let mut next_live = self.live;
        let mut next_high = self.high;
        let mut next_holds = self.holds;

        for dimension in Dimension::ALL {
            let reserved = reservation.demand.get(dimension);
            let real = actual.get(dimension);
            if real > reserved {
                return Err(BudgetFailure::Invariant(dimension));
            }
            let held = self.holds.get(dimension);
            if held < reserved {
                return Err(BudgetFailure::Invariant(dimension));
            }
            next_holds.values[dimension.index()] = held - reserved;

            if dimension.is_peak() {
                let live = self
                    .live
                    .get(dimension)
                    .checked_add(real)
                    .ok_or(BudgetFailure::Invariant(dimension))?;
                if live > self.limits.get(dimension) {
                    return Err(BudgetFailure::Invariant(dimension));
                }
                next_live.values[dimension.index()] = live;
                next_high.values[dimension.index()] = self.high.get(dimension).max(live);
            } else {
                let used = self
                    .usage
                    .get(dimension)
                    .checked_add(real)
                    .ok_or(BudgetFailure::Invariant(dimension))?;
                if used > self.limits.get(dimension) {
                    return Err(BudgetFailure::Invariant(dimension));
                }
                next_usage.values[dimension.index()] = used;
            }
        }

        self.usage = next_usage;
        self.live = next_live;
        self.high = next_high;
        self.holds = next_holds;
        Ok(())
    }

    /// Return an unused reservation in full. Usage, live occupancy and the
    /// high-water marks are unchanged.
    pub fn release(&mut self, reservation: Reservation) -> Result<(), BudgetFailure> {
        let mut next = self.holds;
        for dimension in Dimension::ALL {
            let reserved = reservation.demand.get(dimension);
            let held = self.holds.get(dimension);
            if held < reserved {
                return Err(BudgetFailure::Invariant(dimension));
            }
            next.values[dimension.index()] = held - reserved;
        }
        self.holds = next;
        Ok(())
    }

    /// Lower current live occupancy at a scope exit. Cumulative dimensions
    /// cannot be released: a nonzero value there is an invariant failure.
    /// Cumulative usage and historical peaks are never reduced.
    pub fn release_live(&mut self, occupancy: Demand) -> Result<(), BudgetFailure> {
        let mut next = self.live;
        for dimension in Dimension::ALL {
            let amount = occupancy.get(dimension);
            if amount == 0 {
                continue;
            }
            if !dimension.is_peak() {
                return Err(BudgetFailure::Invariant(dimension));
            }
            let live = self.live.get(dimension);
            if amount > live {
                return Err(BudgetFailure::Invariant(dimension));
            }
            next.values[dimension.index()] = live - amount;
        }
        self.live = next;
        Ok(())
    }
}
