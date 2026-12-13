// Returns (remainder, quotient).
fn divide(dividend: u32, divisor: u32) -> (u32, u32) { (dividend % divisor, dividend / divisor) }
fn midpoint(a: (f64, f64), b: (f64, f64)) -> (f64, f64) { ((a.0 + b.0) / 2.0, (a.1 + b.1) / 2.0) }
fn hours_and_minutes(minutes: u32) -> (u32, u32) { divide(minutes, 60) }
