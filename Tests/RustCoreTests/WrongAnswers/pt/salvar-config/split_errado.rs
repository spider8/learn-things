use std::collections::BTreeMap;
use std::fs;
use std::io;
use std::path::Path;
fn salvar_config(p: &Path, d: &BTreeMap<String, String>) -> io::Result<()> {
    let s: String = d.iter().map(|(k, v)| format!("{k}={v}\n")).collect();
    fs::write(p, s)
}
fn ler_config(p: &Path) -> io::Result<BTreeMap<String, String>> {
    let raw = fs::read_to_string(p)?;
    let mut map = BTreeMap::new();
    for line in raw.lines() {
        let parts: Vec<&str> = line.split('=').collect();
        if parts.len() == 2 { map.insert(parts[0].trim().into(), parts[1].trim().into()); }
    }
    Ok(map)
}
