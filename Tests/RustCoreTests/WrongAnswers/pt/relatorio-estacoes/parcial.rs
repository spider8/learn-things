use std::collections::BTreeMap;

fn relatorio(texto: &str) -> Result<Vec<(String, i64)>, usize> {
    let mut totals: BTreeMap<&str, i64> = BTreeMap::new();
    for (idx, line) in texto.lines().filter(|l| !l.trim().is_empty()).enumerate() {
        let line_no = idx + 1;
        let (name, raw) = line.split_once(',').ok_or(line_no)?;
        let name = name.trim();
        if name.is_empty() { return Err(line_no); }
        let value: i32 = raw.trim().parse().map_err(|_| line_no)?;
        *totals.entry(name).or_insert(0) += i64::from(value);
    }
    Ok(totals.into_iter().map(|(k, v)| (k.to_string(), v)).collect())
}

fn main() {
    println!("{:?}", relatorio("Sol,12\n\nLua,-3\nSol,8"));
}
