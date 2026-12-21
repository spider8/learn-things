// Um HashMap soma certo, mas entrega as estações em qualquer ordem.
use std::collections::HashMap;

fn agrupar(leituras: &[(&str, i32)]) -> Vec<(String, i64)> {
    let mut totais: HashMap<&str, i64> = HashMap::new();
    for &(nome, n) in leituras {
        *totais.entry(nome).or_insert(0) += i64::from(n);
    }
    totais.into_iter().map(|(k, v)| (k.to_string(), v)).collect()
}

fn main() {}
