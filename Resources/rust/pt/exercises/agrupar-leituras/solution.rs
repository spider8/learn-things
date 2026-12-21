use std::collections::BTreeMap;

fn agrupar(leituras: &[(&str, i32)]) -> Vec<(String, i64)> {
    let mut totais: BTreeMap<&str, i64> = BTreeMap::new();
    for &(nome, n) in leituras {
        *totais.entry(nome).or_insert(0) += i64::from(n);
    }
    totais.into_iter().map(|(k, v)| (k.to_string(), v)).collect()
}

fn main() {
    println!("{:?}", agrupar(&[("Sol", 12), ("Lua", -3), ("Sol", 8)]));
}
