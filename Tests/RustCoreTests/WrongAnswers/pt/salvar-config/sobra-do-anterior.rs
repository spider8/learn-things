use std::io::Write;
use std::collections::BTreeMap;
use std::fs;
use std::io;
use std::path::Path;

fn save_config(path: &Path, data: &BTreeMap<String, String>) -> io::Result<()> {
    let mut file = fs::OpenOptions::new().create(true).write(true).truncate(false).open(path)?;
    for (k, v) in data {
        writeln!(file, "{k}={v}")?;
    }
    Ok(())
}

fn load_config(path: &Path) -> io::Result<BTreeMap<String, String>> {
    let raw = fs::read_to_string(path)?;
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
    let _ = save_config(&p, &BTreeMap::new());
}
