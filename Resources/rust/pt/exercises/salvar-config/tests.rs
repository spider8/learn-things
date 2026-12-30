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

/// Cada par é gravado como chave=valor, um por linha
#[test]
fn caso_4() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-4-{}.ini", std::process::id()));
    let data = BTreeMap::from([("a".to_string(), "1".to_string()), ("b".to_string(), "2".to_string())]);
    salvar_config(&p, &data).unwrap();
    let raw = fs::read_to_string(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(raw.lines().collect::<Vec<_>>(), ["a=1", "b=2"]);
}

/// Um `#` dentro do valor não é comentário
#[test]
fn caso_5() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-5-{}.ini", std::process::id()));
    let data = BTreeMap::from([("cor".to_string(), "#fff".to_string())]);
    salvar_config(&p, &data).unwrap();
    let loaded = ler_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(loaded, data);
}

/// Salvar de novo troca o arquivo inteiro
#[test]
fn caso_6() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-6-{}.ini", std::process::id()));
    let antes = BTreeMap::from([("host".to_string(), "127.0.0.1".to_string()), ("porta".to_string(), "8080".to_string())]);
    let depois = BTreeMap::from([("porta".to_string(), "80".to_string())]);
    salvar_config(&p, &antes).unwrap();
    salvar_config(&p, &depois).unwrap();
    let lido = ler_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(lido, depois);
}
