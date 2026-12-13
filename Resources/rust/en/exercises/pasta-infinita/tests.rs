use super::*;

/// A folder on its own
#[test]
fn alone() {
    let f = Folder { name: String::from("docs"), inside: None };
    assert_eq!(path(&f), "docs");
}

/// Folders inside folders
#[test]
fn nested() {
    let vacation = Folder { name: String::from("vacation"), inside: None };
    let year = Folder { name: String::from("2026"), inside: Some(Box::new(vacation)) };
    let photos = Folder { name: String::from("photos"), inside: Some(Box::new(year)) };
    assert_eq!(path(&photos), "photos/2026/vacation");
}
