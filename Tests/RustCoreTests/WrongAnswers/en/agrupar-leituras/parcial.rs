use std::collections::BTreeMap;

fn group(readings: &[(&str, i32)]) -> Vec<(String, i64)> {
    let mut totals: BTreeMap<&str, i32> = BTreeMap::new();
    for &(name, n) in readings {
        *totals.entry(name).or_insert(0) = totals.get(name).copied().unwrap_or(0).wrapping_add(n);
    }
    totals.into_iter().map(|(k, v)| (k.to_string(), i64::from(v))).collect()
}

fn main() {
    println!("{:?}", group(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]));
}
