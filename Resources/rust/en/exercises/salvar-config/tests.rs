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

/// Each pair is written as key=value, one per line
#[test]
fn case_4() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-4-{}.ini", std::process::id()));
    let data = BTreeMap::from([("a".to_string(), "1".to_string()), ("b".to_string(), "2".to_string())]);
    save_config(&p, &data).unwrap();
    let raw = fs::read_to_string(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(raw.lines().collect::<Vec<_>>(), ["a=1", "b=2"]);
}

/// A `#` inside a value is not a comment
#[test]
fn case_5() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-5-{}.ini", std::process::id()));
    let data = BTreeMap::from([("color".to_string(), "#fff".to_string())]);
    save_config(&p, &data).unwrap();
    let loaded = load_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(loaded, data);
}

/// Saving again replaces the whole file
#[test]
fn case_6() {
    let p = std::env::temp_dir().join(format!("learnrust-cfg-6-{}.ini", std::process::id()));
    let before = BTreeMap::from([("host".to_string(), "127.0.0.1".to_string()), ("port".to_string(), "8080".to_string())]);
    let after = BTreeMap::from([("port".to_string(), "80".to_string())]);
    save_config(&p, &before).unwrap();
    save_config(&p, &after).unwrap();
    let loaded = load_config(&p).unwrap();
    let _ = fs::remove_file(&p);
    assert_eq!(loaded, after);
}
