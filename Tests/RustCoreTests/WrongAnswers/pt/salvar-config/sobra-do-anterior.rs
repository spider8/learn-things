use std::io::Write;
use std::collections::BTreeMap;
use std::fs;
use std::io;
use std::path::Path;

fn salvar_config(caminho: &Path, dados: &BTreeMap<String, String>) -> io::Result<()> {
    let mut arquivo = fs::OpenOptions::new().create(true).write(true).truncate(false).open(caminho)?;
    for (k, v) in dados {
        writeln!(arquivo, "{k}={v}")?;
    }
    Ok(())
}

fn ler_config(caminho: &Path) -> io::Result<BTreeMap<String, String>> {
    let raw = fs::read_to_string(caminho)?;
    let mut map = BTreeMap::new();
    for line in raw.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() || trimmed.starts_with('#') {
            continue;
        }
        if let Some((k, v)) = trimmed.split_once('=') {
            let key = k.trim();
            if !key.is_empty() {
                map.insert(key.to_string(), v.trim().to_string());
            }
        }
    }
    Ok(map)
}

fn main() {
    let p = std::env::temp_dir().join("cfg_demo.txt");
    let _ = salvar_config(&p, &BTreeMap::new());
}
