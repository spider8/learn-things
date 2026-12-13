use std::collections::BTreeMap;

fn relatorio(texto: &str) -> Result<Vec<(String, i64)>, usize> {
    let _ = texto;
    Ok(Vec::new())
}

fn main() {
    println!("{:?}", relatorio("Sol,12\n\nLua,-3\nSol,8"));
}
