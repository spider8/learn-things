fn summary<'a>(totals: &[(&'a str, i64)], min: i64, max: i64) -> (Vec<String>, Option<&'a str>) {
    let mut lines = Vec::new();
    let mut highest = min;
    let mut best = None;
    for &(name, total) in totals {
        if total >= min && total <= max {
            lines.push(format!("{name}: {total}"));
            if total > highest {
                highest = total;
                best = Some(name);
            }
        }
    }
    (lines, best)
}

fn main() {
    println!("{:?}", summary(&[("Moon", -3), ("Sol", 20)], -10, 30));
}
