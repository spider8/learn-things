use std::collections::BTreeMap;

fn group(readings: &[(&str, i32)]) -> Vec<(String, i64)> {
    let _ = readings;
    Vec::new()
}

fn main() {
    println!("{:?}", group(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]));
}
