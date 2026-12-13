use std::collections::BTreeMap;
use std::fs;
use std::io;
use std::path::Path;

fn salvar_config(caminho: &Path, dados: &BTreeMap<String, String>) -> io::Result<()> {
    let _ = (caminho, dados);
    Ok(())
}

fn ler_config(caminho: &Path) -> io::Result<BTreeMap<String, String>> {
    let _ = caminho;
    Ok(BTreeMap::new())
}

fn main() {
    let p = std::env::temp_dir().join("cfg_demo.txt");
    let _ = salvar_config(&p, &BTreeMap::new());
}
