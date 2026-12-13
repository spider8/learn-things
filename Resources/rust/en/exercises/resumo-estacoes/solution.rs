fn summary<'a>(totals: &[(&'a str, i64)], min: i64, max: i64) -> (Vec<String>, Option<&'a str>) {
    let mut lines = Vec::new();
    let mut best: Option<(&'a str, i64)> = None;
    for &(name, total) in totals {
        if total >= min && total <= max {
            lines.push(format!("{name}: {total}"));
            if best.map_or(true, |(_, b)| total > b) {
                best = Some((name, total));
            }
        }
    }
    (lines, best.map(|(n, _)| n))
}

fn main() {
    println!("{:?}", summary(&[("Lua", -3), ("Sol", 20)], -10, 30));
}
