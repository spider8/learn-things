use std::collections::BTreeMap;

fn agrupar(leituras: &[(&str, i32)]) -> Vec<(String, i64)> {
    let _ = leituras;
    Vec::new()
}

fn main() {
    println!("{:?}", agrupar(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]));
}
