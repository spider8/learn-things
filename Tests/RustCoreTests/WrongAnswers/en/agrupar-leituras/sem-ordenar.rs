// A HashMap adds up fine, but hands out the stations in any order.
use std::collections::HashMap;

fn group(readings: &[(&str, i32)]) -> Vec<(String, i64)> {
    let mut totals: HashMap<&str, i64> = HashMap::new();
    for &(name, n) in readings {
        *totals.entry(name).or_insert(0) += i64::from(n);
    }
    totals.into_iter().map(|(k, v)| (k.to_string(), v)).collect()
}

fn main() {}
