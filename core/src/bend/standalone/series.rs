//! One source, one accumulator. Preserve the exact dyadic subset of Slang's
//! double arithmetic. Prove every intermediate before combining adjacent maps.
use super::{
    fold::{self, Fold},
    reject, Output, Path, Value, R,
};
use crate::bend::ir::{Block, End, Ex, Fun, Stmt, P};
use std::fmt::Write;
use std::rc::Rc;

pub(super) const SCAN_SLOTS: [&str; 16] = [
    "matches", "second", "line3", "line4", "line5", "line6", "line7", "line8",
    "decimal1", "decimal2", "decimal3", "decimal4",
    "decimal5", "decimal6", "decimal7", "decimal8",
];
const MAX_EXACT: u64 = 1 << 53;
fn argc_limit() -> R<u64> {
    prove("indices", 0, 1)
        .map(|last| last + 1)
        .ok_or_else(|| super::Stop::Error("standalone: missing argument bound".into()))
}

#[derive(Clone, PartialEq, Eq)]
enum Source {
    Matches(&'static str),
    ScanPair(Rc<Series>, &'static str, Rc<Series>),
    Values(Rc<Vec<i32>>),
    Indices(Option<u32>), // None means the actual argument count
}

#[derive(Clone, PartialEq, Eq)]
struct Choice {
    original: bool,
    test: Rc<Series>,
    yes: Rc<Series>,
    no: Rc<Series>,
    predicate: &'static str,
    threshold: i32,
    steps: usize,
}

#[derive(Clone, PartialEq, Eq)]
pub(super) struct Series {
    choices: Vec<Rc<Choice>>,
    source: Source,
    bound: u64,
    ops: Vec<(P, Option<i32>)>, // None selects argc
    after: Vec<(P, Option<i32>)>,
    steps: usize,
    fold: Option<Fold>,
    divisor: Option<u32>,
    // Ordered SSE2 suffix on a reduction. The exact numerator is still
    // available for later branches and uses of the original reduction.
    floating: Vec<(&'static str, u64)>,
    // Two independent reductions and their scalar binary64 operation.
    pair: Option<(Rc<Series>, &'static str, Rc<Series>)>,
    // Scale and ordered operations applied before each reduction step.
    lane_fp: Option<(u32, Vec<(&'static str, u64)>)>,
}

pub(super) fn integer(x: f64) -> R<i32> {
    if x.fract() == 0. && x >= i32::MIN as f64 && x <= i32::MAX as f64 {
        Ok(x as i32)
    } else {
        reject("array literals and coefficients must be signed 32-bit integers")
    }
}

// The compiler supplies exact magnitudes only. Keep the Slang proof
// embedded so a bounds check never starts an external process.
fn prove(kind: &str, x: u64, amount: u64) -> Option<u64> {
    if x > MAX_EXACT || amount > MAX_EXACT {
        return None;
    }
    proof_input(kind, x.to_string(), amount)
}
fn proof_input(kind: &str, input: String, amount: u64) -> Option<u64> {
    use crate::bend::llvm::{run_stage, Stage};
    let stage = Stage {
        name: "proof",
        source: include_str!("../proof.s"),
    };
    let result = run_stage(
        None,
        stage,
        [kind.to_owned(), input, amount.to_string()].into(),
    )
    .ok()?;
    result
        .trim()
        .parse::<u64>()
        .ok()
        .filter(|v| *v <= MAX_EXACT)
}

impl Series {
    // A byte can complete at most one counted transition.
    pub(super) fn matches(mode: &'static str, bound: u64) -> Self {
        Self {
            source: Source::Matches(mode),
            fold: Some(Fold::Sum),
            bound,
            ..Self::empty()
        }
    }

    pub(super) fn match_slot(&self) -> Option<u8> {
        if self.is_float() || self.divisor.is_some() || !self.after.is_empty() {
            return None;
        }
        self.scan_slot()
    }

    pub(super) fn index_slot(&self) -> R<(u8, i32)> {
        if let (Some(slot), None) = (self.scan_slot(), self.divisor) {
            match self.after.as_slice() {
                [] => return Ok((slot, 0)),
                [(P::Add, Some(offset))] => return Ok((slot, *offset)),
                _ => {}
            }
        }
        reject("expected a scanned integer with a constant offset")
    }

    pub(super) fn twice_count(&self, count: &Value) -> bool {
        matches!(count, Value::Reduced(n) if n.match_slot().is_some()
            && self.scan_slot() == n.match_slot() && self.divisor.is_none()
            && self.after.as_slice() == [(P::Mul, Some(2))])
    }

    fn scan_slot(&self) -> Option<u8> {
        if self.is_float() {
            return None;
        }
        match self.source {
            Source::Matches(mode) => SCAN_SLOTS.iter().position(|&s| s == mode).map(|i| i as u8),
            _ => None,
        }
    }

    pub(super) fn empty() -> Self {
        Self {
            choices: Vec::new(),
            source: Source::Values(Rc::default()),
            bound: 0,
            ops: Vec::new(),
            after: Vec::new(),
            steps: 0,
            fold: None,
            divisor: None,
            floating: Vec::new(),
            lane_fp: None,
            pair: None,
        }
    }

    pub(super) fn choose(
        test: &Rc<Self>,
        predicate: &'static str,
        threshold: i32,
        a: &Value,
        b: &Value,
    ) -> R<Value> {
        let (Value::Item(yes), Value::Item(no)) = (a, b) else {
            return reject("lane alternatives must transform the item");
        };
        if yes.is_float() || no.is_float() || test.is_float() {
            return reject("floating choice arms need a scalar reduction first");
        }
        // Each decision consumes the previous decision's numerator. Keep
        // their shared prefix once, never enumerate the Cartesian product.
        // A repeated selector instead specializes the previous two arms.
        // An independent guard reads the source while both arms consume
        // the same computed prefix. Preserve repeated-guard specialization.
        let original = test.choices.is_empty()
            && yes.choices == no.choices
            && yes.choices.last().is_some_and(|c| {
                yes.choices.len() > 1
                    || c.test.ops != test.ops
                    || c.test.divisor != test.divisor
                    || c.predicate != predicate
                    || c.threshold != threshold
            });
        let prefix = if original {
            &yes.choices
        } else {
            &test.choices
        };
        let specialize = |arm: &Rc<Self>, take_yes: bool| -> R<Rc<Self>> {
            if arm.choices == *prefix {
                return Ok(arm.clone());
            }
            let Some((c, earlier)) = arm.choices.split_last() else {
                return reject("lane alternatives need a common input");
            };
            if c.original
                || earlier != prefix
                || c.test.ops != test.ops
                || c.test.divisor != test.divisor
                || c.test.source != test.source
                || c.predicate != predicate
                || c.threshold != threshold
                || !c.yes.choices.is_empty()
                || !c.no.choices.is_empty()
            {
                // Retain different pure suffixes inside their own arms.
                if arm.choices.starts_with(prefix) {
                    return Ok(arm.clone());
                }
                return reject("lane choices need a common input");
            }
            let mut data = if take_yes {
                c.yes.clone()
            } else {
                c.no.clone()
            };
            let lane = Rc::make_mut(&mut data);
            lane.choices = prefix.clone();
            lane.steps += prefix.last().map_or(0, |c| c.steps);
            for &(op, k) in &arm.ops {
                lane.apply(op, &k.map_or(Value::Count, |x| Value::Num(x as f64)))?;
            }
            lane.divisor = arm.divisor;
            Ok(data)
        };
        let (mut yes, mut no) = (specialize(yes, true)?, specialize(no, false)?);
        Self::align(&mut yes, &mut no)?;
        if yes.source != test.source || no.source != test.source {
            return reject("lane choices must share a source");
        }
        if yes == no {
            return Ok(Value::Item(yes));
        }
        let base = prefix.last().map_or(0, |c| c.steps);
        let test_cost = if original {
            test.steps
        } else {
            test.steps - base
        };
        let steps = test_cost + yes.steps + (no.steps - base) + 1;
        if steps > 128 {
            return reject("lane choices exceed 128 operations");
        }
        let suffix = |mut x: Rc<Self>| {
            let data = Rc::make_mut(&mut x);
            data.choices.drain(..prefix.len());
            data.steps -= base;
            x
        };
        let mut choices = prefix.clone();
        choices.push(Rc::new(Choice {
            original,
            test: if original {
                test.clone()
            } else {
                suffix(test.clone())
            },
            yes: suffix(yes.clone()),
            no: suffix(no.clone()),
            predicate,
            threshold,
            steps,
        }));
        Ok(Value::Item(Rc::new(Self {
            choices,
            source: test.source.clone(),
            steps,
            bound: yes.bound.max(no.bound),
            divisor: yes.divisor,
            ..Self::empty()
        })))
    }

    // A merged index can become constant again after a native branch.
    // Only index materialized literals, never the source of a pending map.
    pub(super) fn literals(&self) -> R<&[i32]> {
        let Source::Values(xs) = &self.source else {
            return reject("expected literal list");
        };
        if !self.floating.is_empty()
            || self.lane_fp.is_some()
            || !self.choices.is_empty()
            || self.divisor.is_some()
            || !self.ops.is_empty()
            || self.fold.is_some()
            || !self.after.is_empty()
            || self.pair.is_some()
        {
            return reject("expected unmodified literal list");
        }
        Ok(xs)
    }

    pub(super) fn push(&mut self, x: f64) -> R<()> {
        if self.literals()?.len() >= 4096 {
            return reject("literal list too large");
        }
        let x = integer(x)?;
        self.bound = self.bound.max(x.unsigned_abs() as u64);
        let Source::Values(xs) = &mut self.source else { unreachable!() };
        Rc::make_mut(xs).push(x);
        Ok(())
    }

    pub(super) fn apply(&mut self, op: P, rhs: &Value) -> R<()> {
        let arg = match rhs {
            Value::Num(x) => Some(integer(*x)?),
            Value::Count => None,
            _ => return reject("expected a literal or argc as the right operand of a lane"),
        };
        let magnitude = match arg {
            Some(k) => k.unsigned_abs() as u64,
            None => argc_limit()?,
        };
        let kind = match op {
            P::Add | P::Sub => "add",
            P::Mul => "mul",
            _ => return reject("unsupported lane operation"),
        };
        self.steps += 1;
        let Some(bound) = prove(kind, self.bound, magnitude) else {
            return reject("lane exceeds exact integer range");
        };
        self.bound = bound;
        if self.steps > 128 {
            return reject("lane exceeds exact integer range or 128 operations");
        }
        // Compress constants only after proving the original operations exact.
        let (mut op, mut arg) = match (op, arg) {
            (P::Sub, Some(k)) if k != i32::MIN => (P::Add, Some(-k)),
            pair => pair,
        };
        // A scalar offset is applied once, never once per item.
        let ops = if self.fold.is_some() {
            &mut self.after
        } else {
            &mut self.ops
        };
        if let (Some(&(prev, Some(x))), Some(y)) = (ops.last(), arg) {
            let merged = match (prev, op) {
                (P::Add, P::Add) => x.checked_add(y),
                (P::Mul, P::Mul) => x.checked_mul(y),
                _ => None,
            };
            if let Some(k) = merged {
                ops.pop();
                op = prev;
                arg = Some(k);
            }
        }
        if !matches!((op, arg), (P::Add, Some(0)) | (P::Mul, Some(1))) {
            ops.push((op, arg));
        }
        Ok(())
    }

    // Recompute the bound after coalescing adjacent arithmetic.
    // A per-item selection only contributes the larger of its two arms.
    fn lane_bound(&self, input: u64, argc: u64) -> Option<u64> {
        let (steps, code) = self.lane_code(false);
        if steps == 0 {
            return Some(input);
        }
        proof_input("lane", format!("{input} {argc}{code}"), steps as u64)
    }

    fn reduce(&mut self, op: Fold) -> R<()> {
        if !self.floating.is_empty() {
            if !matches!(op, Fold::Sum | Fold::Product) {
                return reject("rounded maps require sum or product");
            }
            self.lane_fp = Some((self.scale(), std::mem::take(&mut self.floating)));
            self.divisor = None;
            self.fold = Some(op);
            return Ok(());
        }
        let argc = argc_limit()?;
        let (len, input) = match &self.source {
            Source::Matches(_) | Source::ScanPair(..) => {
                return reject("already reduced byte count")
            }
            Source::Indices(n) => {
                let len = n.map_or(argc, u64::from);
                (len, prove("indices", len, 0))
            }
            Source::Values(xs) => {
                let len = xs.len() as u64;
                let items = xs
                    .iter()
                    .map(|v| v.unsigned_abs().to_string())
                    .collect::<Vec<_>>()
                    .join(" ");
                (len, proof_input("literal", items, len))
            }
        };
        let Some(input) = input else {
            return reject("cannot prove source range");
        };
        if op == Fold::Product && self.divisor.is_some() {
            return reject("fractional product requires a variable scale");
        }
        let Some(bound) = self.lane_bound(input, argc) else {
            return reject("cannot prove mapped range");
        };
        self.bound = match op {
            Fold::Sum => prove("mul", bound, len),
            Fold::Product => prove("product", bound, len),
            _ => Some(bound),
        }
        .ok_or_else(|| {
            super::Stop::Error("standalone: reduction exceeds proven exact integer range".into())
        })?;
        self.fold = Some(op);
        Ok(())
    }

    fn encode(operations: &[(P, Option<i32>)]) -> (usize, String) {
        let mut body = String::new();
        for &(op, arg) in operations {
            let kind = match op {
                P::Add => "add",
                P::Sub => "sub",
                P::Mul => "mul",
                _ => unreachable!(),
            };
            write!(
                body,
                " {kind} {}",
                arg.map_or("argc".into(), |k| k.to_string())
            )
            .unwrap();
        }
        (operations.len(), body)
    }

    fn numerator(&self, mut x: f64, input: f64) -> Option<f64> {
        for c in &self.choices {
            let test = c
                .test
                .numerator(if c.original { input } else { x }, input)?;
            let k = c.threshold as f64;
            let yes = match c.predicate {
                "eq" => test == k,
                "lt" => test < k,
                "gt" => test > k,
                "le" => test <= k,
                "ge" => test >= k,
                _ => return None,
            };
            x = if yes { &c.yes } else { &c.no }.numerator(x, input)?;
        }
        for &(kind, arg) in &self.ops {
            let y = arg? as f64;
            x = match kind {
                P::Add => x + y,
                P::Sub => x - y,
                P::Mul => x * y,
                _ => return None,
            };
        }
        Some(x)
    }

    // A fixed source with no live captures can fold even after an input or
    // a previously unresolved loop. Bound compile time for long ranges.
    fn constant(&self, op: Fold) -> Option<f64> {
        let len = match &self.source {
            Source::Matches(_) | Source::ScanPair(..) => return None,
            Source::Indices(n) => (*n)? as usize,
            Source::Values(xs) => xs.len(),
        };
        if len.saturating_mul(self.steps + 1) > 65536 {
            return None;
        }
        let mut acc = if op == Fold::Product { 1.0 } else { 0.0 };
        for i in 0..len {
            let x = match &self.source {
                Source::Matches(_) | Source::ScanPair(..) => return None,
                Source::Indices(_) => i as f64,
                Source::Values(xs) => xs[i] as f64,
            };
            let mut x = self.numerator(x, x)?;
            if let Some((scale, ops)) = &self.lane_fp {
                x /= *scale as f64;
                for &(kind, bits) in ops {
                    let y = f64::from_bits(bits);
                    x = match kind {
                        "add" => x + y,
                        "sub" => x - y,
                        "mul" => x * y,
                        "div" => x / y,
                        _ => return None,
                    };
                }
            }
            acc = match op {
                Fold::Sum => acc + x,
                Fold::Product => acc * x,
                Fold::Min if i == 0 || x < acc => x,
                Fold::Max if i == 0 || x > acc => x,
                _ => acc,
            };
        }
        Some(acc / self.scale() as f64)
    }

    // Keep a dyadic value as an integer numerator in the live registers.
    // Scaling by powers of two is exact. apply() checks each numerator
    // before it can be reassociated or merged with earlier operations.
    pub(super) fn scale(&self) -> u32 {
        self.divisor.unwrap_or(1)
    }

    fn set_scale(&mut self, d: u32) -> R<()> {
        if !d.is_power_of_two() || d > 65536 {
            return reject("expected a positive power of two up to 65536");
        }
        self.divisor = (d > 1).then_some(d);
        Ok(())
    }

    pub(super) fn divide(&mut self, k: f64) -> R<()> {
        if !k.is_finite() || k == 0.0 {
            return reject("expected a nonzero power of two");
        }
        if k.abs() < 1.0 {
            let reciprocal = 1.0 / k;
            let factor = integer(reciprocal)?;
            if !factor.unsigned_abs().is_power_of_two() || k * reciprocal != 1.0 {
                return reject("expected a power of two");
            }
            return self.apply(P::Mul, &Value::Num(reciprocal));
        }
        let d = integer(k)?;
        self.set_scale(self.scale().saturating_mul(d.unsigned_abs()))?;
        if d < 0 {
            self.apply(P::Mul, &Value::Num(-1.0))?;
        }
        Ok(())
    }

    fn rescale(&mut self, target: u32) -> R<()> {
        if target != self.scale() {
            self.apply(P::Mul, &Value::Num((target / self.scale()) as f64))?;
            self.set_scale(target)?;
        }
        Ok(())
    }

    // Find the smallest common binary grid, without rounding the literal.
    fn grid(x: f64, d: u32) -> R<(i32, u32)> {
        if x.is_finite() {
            if let Some(scale) = proof_input("grid", x.abs().to_string(), d.into()) {
                if scale <= 65536 && scale >= d as u64 && scale.is_power_of_two() {
                    return Ok((integer(x * scale as f64)?, scale as u32));
                }
            }
        }
        reject("literal needs more than 16 binary fractional bits")
    }

    pub(super) fn scalar(&mut self, op: P, rhs: &Value) -> R<()> {
        let Value::Num(x) = rhs else {
            if self.divisor.is_some() && op != P::Mul {
                return reject("expected literal offset for fractional result");
            }
            return self.apply(op, rhs);
        };
        if op == P::Mul {
            let (n, d) = Self::grid(*x, 1)?;
            self.set_scale(self.scale().saturating_mul(d))?;
            self.apply(op, &Value::Num(n as f64))
        } else {
            let n = self.threshold(*x)?;
            self.apply(op, &Value::Num(n as f64))
        }
    }

    pub(super) fn threshold(&mut self, x: f64) -> R<i32> {
        let (n, d) = Self::grid(x, self.scale())?;
        self.rescale(d)?;
        Ok(n)
    }

    pub(super) fn is_float(&self) -> bool {
        self.pair.is_some() || self.lane_fp.is_some() || !self.floating.is_empty()
    }

    // Keep exact integer arithmetic checked. Only a fractional coefficient
    // or non-dyadic divisor starts a rounded suffix.
    pub(super) fn arithmetic(xs: &Rc<Self>, op: P, rhs: &Value) -> R<Value> {
        if let Value::Reduced(right) = rhs {
            if let (Some(a), Some(b)) = (xs.scan_slot(), right.scan_slot()) {
                if a == b || !matches!(op, P::Add | P::Sub | P::Mul) {
                    return reject("expected distinct scan totals and +, - or *");
                }
                let (mut lhs, mut rhs) = (xs.clone(), right.clone());
                let kind = match op {
                    P::Add => "add",
                    P::Sub => "sub",
                    _ => "mul",
                };
                if op != P::Mul {
                    Self::align(&mut lhs, &mut rhs)?;
                }
                let proof = if op == P::Mul { "mul" } else { "add" };
                let Some(bound) = prove(proof, lhs.bound, rhs.bound) else {
                    return reject("combined scan totals exceed exact integer range");
                };
                let steps = lhs.steps + rhs.steps + 1;
                if steps > 128 {
                    return reject("combined scan totals exceed 128 operations");
                }
                // Preserve compact memory operands for raw sums and differences.
                let source = match (op, a, b) {
                    _ if a > 1 || b > 1 || !lhs.after.is_empty() || !rhs.after.is_empty() || op == P::Mul => {
                        Source::ScanPair(lhs.clone(), kind, rhs.clone())
                    }
                    (P::Add, _, _) => Source::Matches("bothsum"),
                    (P::Sub, 0, _) => Source::Matches("leftdiff"),
                    _ => Source::Matches("rightdiff"),
                };
                let mut result = Self {
                    source,
                    bound,
                    steps,
                    fold: Some(Fold::Sum),
                    ..Self::empty()
                };
                result.set_scale(if op == P::Mul {
                    lhs.scale().saturating_mul(rhs.scale())
                } else {
                    lhs.scale()
                })?;
                return Ok(Value::Reduced(Rc::new(result)));
            }
            if xs.fold.is_none() || right.fold.is_none() || !(xs.is_float() || right.is_float()) {
                return reject("expected two reductions with a rounded operand");
            }
            let kind = match op {
                P::Add => "add",
                P::Sub => "sub",
                P::Mul => "mul",
                P::Div => "div",
                _ => return reject("unsupported pair operation"),
            };
            return Ok(Value::Reduced(Rc::new(Self {
                pair: Some((xs.clone(), kind, right.clone())),
                ..Self::empty()
            })));
        }
        let wrap = if xs.fold.is_some() || xs.pair.is_some() {
            Value::Reduced
        } else {
            Value::Item
        };
        let mut result = xs.clone();
        let data = Rc::make_mut(&mut result);
        if !xs.is_float() {
            let checked = match (op, rhs) {
                (P::Div, Value::Num(k)) => data.divide(*k),
                _ => data.scalar(op, rhs),
            };
            match checked {
                Ok(()) => return Ok(wrap(result)),
                Err(e) => {
                    let Value::Num(n) = rhs else { return Err(e) };
                    if op != P::Div && n.fract() == 0.0 {
                        return Err(e);
                    }
                    // A failed rescale may have changed the trial copy.
                    *data = (**xs).clone();
                }
            }
        }
        let Value::Num(n) = rhs else {
            return reject("binary64 arithmetic needs a literal");
        };
        if !n.is_finite() || (op == P::Div && *n == 0.0) || data.steps >= 128 {
            return reject("invalid binary64 operand or operation limit");
        }
        let kind = match op {
            P::Div => "div",
            P::Add => "add",
            P::Sub => "sub",
            P::Mul => "mul",
            _ => return reject("unsupported floating operation"),
        };
        data.steps += 1;
        data.floating.push((kind, n.to_bits()));
        Ok(wrap(result))
    }

    fn fp_ops(&self) -> String {
        let prefix = if self.lane_fp.is_some() || self.pair.is_some() {
            "bits "
        } else {
            ""
        };
        format!("{prefix}{}", Self::encode_fp(self.scale(), &self.floating))
    }
    fn encode_fp(d: u32, ops: &[(&str, u64)]) -> String {
        let mut text = (ops.len() + usize::from(d != 1)).to_string();
        if d != 1 {
            write!(text, " div {:016x}", (d as f64).to_bits().swap_bytes()).unwrap();
        }
        for &(op, bits) in ops {
            write!(text, " {op} {:016x}", bits.swap_bytes()).unwrap();
        }
        text
    }

    pub(super) fn align(a: &mut Rc<Self>, b: &mut Rc<Self>) -> R<()> {
        if a.scale() == b.scale() {
            return Ok(());
        }
        let Some(d) = prove("common", a.scale().into(), b.scale().into()) else {
            return reject("cannot align scales");
        };
        let d = d as u32;
        Rc::make_mut(a).rescale(d)?;
        Rc::make_mut(b).rescale(d)
    }

    pub(super) fn join(mut a: Rc<Self>, mut b: Rc<Self>) -> Option<(Rc<Self>, Rc<Self>, u32)> {
        if a.is_float() || b.is_float() || a.fold.is_none() || b.fold.is_none() {
            return None;
        }
        Self::align(&mut a, &mut b).ok()?;
        a.printable().ok()?;
        b.printable().ok()?;
        let d = a.scale();
        Some((a, b, d))
    }

    pub(super) fn printable(&self) -> R<()> {
        if self.is_float() {
            if self.fold.is_none() && self.pair.is_none() {
                return reject("rounded lists must be reduced before printing");
            }
            return Ok(());
        }
        // n / 2^k = n*5^k / 10^k. Below 2^53 scaled units, half an
        // ulp is strictly less than one unit of the decimal grid.
        if self.divisor.is_some()
            && prove("decimal", self.bound, self.scale().trailing_zeros().into()).is_none()
        {
            return reject("cannot prove exact decimal printing for this quotient");
        }
        Ok(())
    }

    pub(super) fn is_fold(&self) -> bool {
        self.fold.is_some() && self.divisor.is_none()
    }

    // Both operands finish before decimal conversion. xmm3 survives
    // the right kernel, including its own ordered accumulator in xmm2.
    pub(super) fn prepare(
        &self,
        saved: super::Saved,
        rows: &mut std::collections::VecDeque<String>,
    ) {
        if let Some((a, op, b)) = &self.pair {
            if saved.0.is_some_and(|s| s.pair == self.pair) {
                return;
            }
            rows.push_back(a.row(saved, Output::FpLeft));
            rows.push_back(b.row((None, None), Output::FpRight(op)));
        }
    }

    pub(super) fn row(&self, saved: super::Saved, output: Output<'_>) -> String {
        // rbx holds the last tested raw fold. rax still holds its transformed
        // value until a new fold is evaluated. argc guards touch neither.
        let same = |s: &&Series| {
            (self.fold.is_some() || self.pair.is_some())
                && self.pair == s.pair
                && self.lane_fp == s.lane_fp
                && self.fold == s.fold
                && self.source == s.source
                && self.choices == s.choices
                && self.ops == s.ops
        };
        let (row, after) = if let Some(s) = saved.0.filter(same) {
            if self.after.starts_with(&s.after) {
                ("0 range 0 current".to_owned(), &self.after[s.after.len()..])
            } else {
                ("0 range 0 saved".to_owned(), self.after.as_slice())
            }
        } else if let Some(s) = saved.1.filter(same) {
            if self.after.starts_with(&s.after) {
                ("0 range 0 prior".to_owned(), &self.after[s.after.len()..])
            } else {
                ("0 range 0 rawprior".to_owned(), self.after.as_slice())
            }
        } else {
            (self.pipeline(), self.after.as_slice())
        };
        let (n, tail) = Self::encode(after);
        if matches!(output, Output::Print)
            && (self.fold.is_some() || self.pair.is_some())
            && (self.is_float() || self.printable().is_err())
        {
            return format!("real {row} {n}{tail} {}", self.fp_ops());
        }
        if let (Some(d), Output::Print) = (self.divisor, &output) {
            if self.fold.is_none() {
                return format!("stream64 {row} {d}");
            }
            return format!("binary64 {row} {n}{tail} {d}");
        }
        match output {
            Output::Guard(jump, rhs, join) => {
                let bound = rhs.map_or("argc".to_owned(), |k| k.to_string());
                format!("guard {row} {n}{tail} {jump} {bound} {join}")
            }
            Output::Float(jump, join, threshold) => {
                format!(
                    "guard {row} {n}{tail} {jump} fp {join} {} {:016x}",
                    self.fp_ops(),
                    threshold.swap_bytes()
                )
            }
            Output::FpLeft => format!("fpleft {row} {n}{tail} {}", self.fp_ops()),
            Output::FpRight(op) => format!("fpright {row} {n}{tail} {} {op}", self.fp_ops()),
            Output::Left => format!("lhs {row} {n}{tail}"),
            Output::Pair(jump, join) => {
                format!("guard {row} {n}{tail} {jump} pair {join}")
            }
            Output::Arm => format!("arm {row} {n}{tail}"),
            Output::Print if after.is_empty() => format!("loop {row}"),
            Output::Print => format!("post {row} {n}{tail}"),
        }
    }

    fn pipeline(&self) -> String {
        if self.pair.is_some() {
            return "0 range 0 combined".into();
        }
        let (len, data) = match &self.source {
            Source::ScanPair(a, op, b) => {
                let term = |v: &Series| {
                    let (n, tail) = Self::encode(&v.after);
                    format!("{} {n}{tail}", v.scan_slot().unwrap())
                };
                return format!("0 range 0 totals {} {} {op}", term(a), term(b));
            }
            Source::Matches(mode) => return format!("0 range 0 {mode}"),
            Source::Indices(len) => (
                len.map_or("argc".into(), |n| n.to_string()),
                "range".to_string(),
            ),
            Source::Values(xs) => {
                let mut data = String::new();
                if xs.iter().enumerate().all(|(i, x)| i as i32 == *x) {
                    data.push_str("range");
                } else {
                    for x in xs.iter() {
                        for b in x.to_le_bytes() {
                            write!(data, "{b:02x}").unwrap();
                        }
                    }
                }
                (xs.len().to_string(), data)
            }
        };
        // Send the original checked lane. The Slang stage chooses the sum algorithm.
        let (count, body) = Self::encode(&self.ops);
        let mode = match self.fold {
            None => "loop",
            Some(Fold::Sum) => "sum",
            Some(Fold::Product) => "product",
            Some(Fold::Min) => "min",
            Some(Fold::Max) => "max",
        };
        let (mode, suffix) = match &self.lane_fp {
            Some((d, ops)) => (
                if mode == "sum" { "fsum" } else { "fproduct" },
                format!(" {}", Self::encode_fp(*d, ops)),
            ),
            None => (mode, String::new()),
        };
        if self.choices.is_empty() {
            return format!("{len} {data} {count} {mode}{body}{suffix}");
        }
        let (total, code) = self.lane_code(false);
        format!("{len} {data} pick {mode} {total}{code}{suffix}")
    }

    fn lane_code(&self, nested: bool) -> (usize, String) {
        let (mut total, body) = Self::encode(&self.ops);
        if self.choices.is_empty() {
            return (total, body);
        }
        let mut code = String::new();
        if nested {
            code.push_str(" enter 0");
            total += 2;
        }
        for c in &self.choices {
            let (nt, t) = Self::encode(&c.test.ops);
            let (ny, y) = c.yes.lane_code(true);
            let (nn, n) = c.no.lane_code(true);
            let begin = if c.original { "original" } else { "begin" };
            total += nt + ny + nn + 4;
            write!(
                code,
                " {begin} 0{t} yes 0{y} no 0{n} {} {}",
                c.predicate, c.threshold
            )
            .unwrap();
        }
        if nested {
            code.push_str(" leave 0");
        }
        code.push_str(&body);
        (total, code)
    }
}

// Match the complete tail-recursive residue of {n~ xs l} fill$ ... fill &&&.
// A prefix of indices may have been unrolled. Other live values must be
// returned unchanged on both paths, including captures for later lanes.
pub(super) fn yields(block: &Block, expected: &[(u32, crate::bend::ir::Ty)]) -> bool {
    matches!(&block.end, End::Yield(v) if v.len()==expected.len() &&
        v.iter().zip(expected).all(|(x,(id,_))|matches!(x,Ex::Var(k) if k==id)))
}

fn indices(f: &Fun, id: usize, actual: &[Value]) -> Option<Vec<Value>> {
    use Stmt::*;
    let [Let(test, _, Ex::App(P::Lt, cmp)), Branch {
        c: Ex::Var(flag),
        t,
        e,
        outs,
    }] = f.body.stmts.as_slice()
    else {
        return None;
    };
    if test != flag || !yields(&f.body, outs) || !e.stmts.is_empty() || outs.len() != f.outs.len() {
        return None;
    }
    let [Ex::Var(i), bound] = cmp.as_slice() else {
        return None;
    };
    let [Let(next, _, Ex::App(P::Add, add)), Let(copy, _, Ex::Var(old)), Let(push, _, Ex::App(op, append)), Call {
        f: again,
        args,
        outs: tail,
    }] = t.stmts.as_slice()
    else {
        return None;
    };
    if old != i
        || !matches!(add.as_slice(),[Ex::Var(v),Ex::Num(1.)] if v==i)
        || *again != id
        || !yields(t, tail)
        || tail.len() != outs.len()
    {
        return None;
    }
    // The same tail loop either appends n or overwrites cell n.
    let (list, fill) = match (op, append.as_slice()) {
        (P::LPush, [Ex::Var(list), Ex::App(P::VN, item)])
            if matches!(item.as_slice(), [Ex::Var(v)] if v == copy) => (list, None),
        (P::LSet, [Ex::Var(list), Ex::Var(v), Ex::App(P::VN, item)]) if v == copy => {
            let [Ex::Num(n)] = item.as_slice() else { return None };
            (list, Some(integer(*n).ok()?))
        }
        _ => return None,
    };
    if f.params.len() != args.len() || actual.len() != args.len() {
        return None;
    }
    let param = |v: &u32| f.params.iter().position(|(p, _)| p == v);
    for ((p, _), arg) in f.params.iter().zip(args) {
        let expected = if p == i {
            next
        } else if p == list {
            push
        } else {
            p
        };
        if !matches!(arg,Ex::Var(v) if v==expected) {
            return None;
        }
    }
    if let Some(value) = fill {
        let Ex::Var(v) = bound else { return None };
        if v == i || v == list || !matches!(actual[param(i)?], Value::Num(0.)) {
            return None;
        }
        let mut row = super::indexed::Row::new(&actual[param(list)?]).ok()?;
        Rc::make_mut(&mut row).fill(&actual[param(v)?], value).ok()?;
        let End::Yield(base) = &e.end else { return None };
        if base.len() != outs.len() {
            return None;
        }
        return base.iter().map(|x| match x {
            Ex::Var(v) if v == list => Some(Value::Indexed(row.clone())),
            Ex::Var(v) if v != i => Some(actual[param(v)?].clone()),
            _ => None,
        }).collect();
    }
    let Value::Array(initial) = &actual[param(list)?] else {
        return None;
    };
    let Source::Values(prefix) = &initial.source else {
        return None;
    };
    if initial.is_float()
        || initial.divisor.is_some()
        || !initial.choices.is_empty()
        || !initial.ops.is_empty()
        || !prefix.iter().enumerate().all(|(j, &v)| j as i32 == v)
        || !matches!(actual[param(i)?],Value::Num(n) if n==prefix.len() as f64)
    {
        return None;
    }
    let len = match bound {
        Ex::Var(v)
            if v != i
                && v != list
                && matches!(actual[param(v)?], Value::Count)
                && prefix.is_empty() =>
        {
            None
        }
        Ex::Num(n) if *n >= prefix.len() as f64 => Some(integer(*n).ok()? as u32),
        _ => return None,
    };
    let End::Yield(base) = &e.end else {
        return None;
    };
    if base.len() != outs.len() {
        return None;
    }
    base.iter()
        .map(|x| match x {
            Ex::Var(v) if v == list => Some(Value::Array(Rc::new(Series {
                choices: Vec::new(),
                source: Source::Indices(len),
                bound: prove(
                    "indices",
                    u64::from(len.unwrap_or(0)),
                    u64::from(len.is_none()),
                )?,
                ops: Vec::new(),
                after: Vec::new(),
                steps: 0,
                fold: None,
                divisor: None,
                floating: Vec::new(),
                lane_fp: None,
                pair: None,
            }))),
            Ex::Var(v) if v != i => Some(actual[param(v)?].clone()),
            _ => None,
        })
        .collect()
}

impl Path<'_> {
    pub(super) fn counted_loop(&self, f: usize, args: &[Ex]) -> R<Vec<Value>> {
        let actual = args.iter().map(|x| self.expr(x)).collect::<R<Vec<_>>>()?;
        if let Some(Some(fun)) = self.funs.get(f) {
            if let Some(vals) = indices(fun, f, &actual) {
                return Ok(vals);
            }
            if let Some((xs, op, outputs)) = fold::recognize(fun, f, &actual) {
                let mut data = (*xs).clone();
                data.reduce(op)?;
                let value = match data.constant(op) {
                    Some(n) => Value::Num(n),
                    None => Value::Reduced(Rc::new(data)),
                };
                let result = outputs
                    .into_iter()
                    .map(|v| v.unwrap_or_else(|| value.clone()))
                    .collect();
                return Ok(result);
            }
            return self.row_loop(fun, f, &actual);
        }
        reject("unrecognized loop or residual call")
    }

    pub(super) fn map(&self, f: usize, xs: &Ex, args: &[Ex]) -> R<Value> {
        let Value::Array(input) = self.expr(xs)? else {
            return reject("map needs numeric input");
        };
        let Some(Some(fun)) = self.funs.get(f) else {
            return reject("missing lane");
        };
        if fun.params.len() != args.len() + 1 || fun.outs.len() != 1 {
            return reject("expected one lane result");
        }
        let mut child = Path {
            plans: self.plans,
            known: self.known,
            funs: &[],
            vars: Default::default(),
            output: String::new(),
            scan: Default::default(),
            system: Default::default(),
            printed: None,
        };
        for ((id, _), arg) in fun.params.iter().zip(args) {
            child.vars.insert(*id, self.expr(arg)?);
        }
        child
            .vars
            .insert(fun.params.last().unwrap().0, Value::Item(input));
        let Ok(mut result) = child.block(&fun.body)? else {
            return reject("exit inside map");
        };
        if !child.system.reads.is_empty()
            || !child.output.is_empty()
            || child.printed.is_some()
            || result.len() != 1
        {
            return reject("expected a pure numeric lane");
        }
        match result.pop() {
            Some(Value::Item(xs)) => Ok(Value::Array(xs)),
            _ => reject("expected arithmetic on the input lane"),
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn slang_sources_and_power_of_two_grids() {
        assert_eq!(prove("indices", 0, 0), Some(0));
        assert_eq!(prove("indices", 0, 1), Some((1 << 20) - 1));
        assert_eq!(
            proof_input("literal", "4 2147483648 9".into(), 3),
            Some(2147483648)
        );
        assert_eq!(proof_input("literal", String::new(), 0), Some(0));
        for k in 0..=16 {
            let scale = 1u32 << k;
            let value = -3.0 / scale as f64;
            assert_eq!(Series::grid(value, 1).ok(), Some((-3, scale)));
            assert_eq!(
                Series::grid(value, 65536).ok(),
                Some((-3 * (65536 / scale) as i32, 65536))
            );
            assert_eq!(
                prove("common", scale as u64, 256),
                Some(scale.max(256) as u64)
            );
        }
        for x in [
            0.1,
            1.0 / 131072.0,
            f64::from_bits(1),
            f64::NAN,
            f64::INFINITY,
        ] {
            assert!(Series::grid(x, 1).is_err());
        }
    }

    #[test]
    fn slang_checks_nested_lane_instructions() {
        let lane = |code: &str| {
            proof_input(
                "lane",
                format!("3 8 {code}"),
                (code.split_whitespace().count() / 2) as u64,
            )
        };
        assert_eq!(lane("add -2 mul argc sub 5"), Some(45));
        assert_eq!(lane("begin 0 mul 3 yes 0 mul 4 no 0 enter 0 original 0 yes 0 add 2 no 0 mul 5 eq 0 leave 0 ge 3 add 2"), Some(17));
        assert_eq!(
            lane("begin 0 yes 0 mul 2147483647 mul 2147483647 no 0 mul 0 lt 1"),
            None
        );
        assert_eq!(lane("bogus 0"), None);
    }

    #[test]
    fn slang_proofs_match_checked_integer_arithmetic() {
        let exact = |x: u64| (x <= MAX_EXACT).then_some(x);
        for (x, n) in [
            (0, 0),
            (0, 54),
            (1, 1048576),
            (2, 53),
            (2, 54),
            (3, 33),
            (3, 34),
            (MAX_EXACT, 1),
            (MAX_EXACT / 3 + 1, 3),
            (MAX_EXACT / 3, 3),
        ] {
            assert_eq!(prove("add", x, n), exact(x.saturating_add(n)));
            assert_eq!(prove("mul", x, n), exact(x.saturating_mul(n)));
            assert_eq!(prove("product", x, n), exact(x.saturating_pow(n as u32)));
        }
        for k in 1..=16 {
            let scale = 5u64.pow(k);
            let top = MAX_EXACT / scale;
            assert_eq!(prove("decimal", top, k.into()), Some(top * scale));
            assert_eq!(prove("decimal", top + 1, k.into()), None);
        }
    }
}
