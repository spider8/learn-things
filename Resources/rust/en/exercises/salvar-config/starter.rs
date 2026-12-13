use std::collections::BTreeMap;
use std::fs;
use std::io;
use std::path::Path;

fn save_config(path: &Path, data: &BTreeMap<String, String>) -> io::Result<()> {
    let _ = (path, data);
    Ok(())
}

fn load_config(path: &Path) -> io::Result<BTreeMap<String, String>> {
    let _ = path;
    Ok(BTreeMap::new())
}

fn main() {
    let p = std::env::temp_dir().join("cfg_demo.txt");
    let _ = save_config(&p, &BTreeMap::new());
}
