use super::*;

/// Uma pasta sozinha
#[test]
fn alone() {
    let f = Folder { name: String::from("docs"), inside: None };
    assert_eq!(path(&f), "docs");
}

/// Pastas dentro de pastas
#[test]
fn nested() {
    let vacation = Folder { name: String::from("férias"), inside: None };
    let year = Folder { name: String::from("2026"), inside: Some(Box::new(vacation)) };
    let photos = Folder { name: String::from("photos"), inside: Some(Box::new(year)) };
    assert_eq!(path(&photos), "photos/2026/férias");
}
