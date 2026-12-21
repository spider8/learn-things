use std::collections::BTreeMap;

fn group(readings: &[(&str, i32)]) -> Vec<(String, i64)> {
    let mut totals: BTreeMap<&str, i64> = BTreeMap::new();
    for &(name, n) in readings {
        *totals.entry(name).or_insert(0) += i64::from(n);
    }
    totals.into_iter().map(|(k, v)| (k.to_string(), v)).collect()
}

fn main() {
    println!("{:?}", group(&[("Sol", 12), ("Moon", -3), ("Sol", 8)]));
}
