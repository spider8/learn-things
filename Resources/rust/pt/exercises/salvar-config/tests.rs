use super::*;

/// Ida e volta em arquivo temporário
#[test]
fn caso_1() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-1-{}.ini", std::process::id()));
    let mut data = BTreeMap::new();
    data.insert("host".into(), "127.0.0.1".into());
    data.insert("query".into(), "a=1&b=2".into());
    salvar_config(&p, &data).unwrap();
    let loaded = ler_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(loaded, data);
}

/// Ignora comentários e linhas em branco
#[test]
fn caso_2() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-2-{}.ini", std::process::id()));
    fs::write(&p, "# comentario\n# tema=claro\n\n  mode = dark  \ninvalid\n").unwrap();
    let loaded = ler_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(loaded.get("mode").map(String::as_str), Some("dark"));
    assert_eq!(loaded.len(), 1);
}

/// Arquivo ausente devolve erro de I/O
#[test]
fn caso_3() {
    let missing = std::env::temp_dir().join("learnrust-does-not-exist-99999.ini");
    assert!(ler_config(&missing).is_err());
}
