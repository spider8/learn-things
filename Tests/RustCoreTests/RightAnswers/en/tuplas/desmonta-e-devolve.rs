fn divide(dividend: u32, divisor: u32) -> (u32, u32) {
    (dividend / divisor, dividend % divisor)
}

fn midpoint(a: (f64, f64), b: (f64, f64)) -> (f64, f64) {
    let (x1, y1) = a;
    let (x2, y2) = b;
    ((x1 + x2) / 2.0, (y1 + y2) / 2.0)
}

fn hours_and_minutes(minutes: u32) -> (u32, u32) {
    let (hours, rest) = divide(minutes, 60);
    (hours, rest)
}

fn main() {
    let (q, r) = divide(17, 5);
    println!("17 / 5 = {q}, remainder {r}");
    println!("{:?}", midpoint((0.0, 0.0), (4.0, 2.0)));
    println!("{:?}", hours_and_minutes(135));
}
