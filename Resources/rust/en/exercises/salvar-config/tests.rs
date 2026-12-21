use super::*;

/// Round-trip on a temporary file
#[test]
fn case_1() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-1-{}.ini", std::process::id()));
    let mut data = BTreeMap::new();
    data.insert("host".into(), "127.0.0.1".into());
    data.insert("query".into(), "a=1&b=2".into());
    save_config(&p, &data).unwrap();
    let loaded = load_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(loaded, data);
}

/// Skips comments and blank lines
#[test]
fn case_2() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-2-{}.ini", std::process::id()));
    fs::write(&p, "# comment\n# theme=light\n\n  mode = dark  \ninvalid\n").unwrap();
    let loaded = load_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(loaded.get("mode").map(String::as_str), Some("dark"));
    assert_eq!(loaded.len(), 1);
}

/// Missing file returns I/O error
#[test]
fn case_3() {
    let missing = std::env::temp_dir().join("learnrust-does-not-exist-99999.ini");
    assert!(load_config(&missing).is_err());
}
