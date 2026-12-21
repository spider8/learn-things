// Only skips lines without `=`: a comment with an `=` becomes a setting.
use std::collections::BTreeMap;
use std::fs;
use std::io;
use std::path::Path;

fn save_config(path: &Path, data: &BTreeMap<String, String>) -> io::Result<()> {
    let mut out = String::new();
    for (k, v) in data {
        out.push_str(k);
        out.push('=');
        out.push_str(v);
        out.push('\n');
    }
    fs::write(path, out)
}

fn load_config(path: &Path) -> io::Result<BTreeMap<String, String>> {
    let raw = fs::read_to_string(path)?;
    let mut map = BTreeMap::new();
    for line in raw.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() {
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
