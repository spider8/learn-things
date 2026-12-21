fn summary<'a>(totals: &[(&'a str, i64)], min: i64, max: i64) -> (Vec<String>, Option<&'a str>) {
    let _ = (totals, min, max);
    (Vec::new(), None)
}

fn main() {
    println!("{:?}", summary(&[("Moon", -3), ("Sol", 20)], -10, 30));
}
