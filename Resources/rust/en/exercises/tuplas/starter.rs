// Implement the three functions; each one returns a tuple.

fn divide(dividend: u32, divisor: u32) -> (u32, u32) {
    (0, 0)
}

fn midpoint(a: (f64, f64), b: (f64, f64)) -> (f64, f64) {
    (0.0, 0.0)
}

fn hours_and_minutes(minutes: u32) -> (u32, u32) {
    (0, 0)
}

fn main() {
    let (q, r) = divide(17, 5);
    println!("17 / 5 = {q}, remainder {r}");
    println!("{:?}", midpoint((0.0, 0.0), (4.0, 2.0)));
    println!("{:?}", hours_and_minutes(135));
}
