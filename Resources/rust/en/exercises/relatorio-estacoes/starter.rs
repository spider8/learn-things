use std::collections::BTreeMap;

fn report(text: &str) -> Result<Vec<(String, i64)>, usize> {
    let _ = text;
    Ok(Vec::new())
}

fn main() {
    println!("{:?}", report("Sol,12\n\nLua,-3\nSol,8"));
}
