use super::*;

/// The items come out separated by commas
#[test]
fn separated_by_commas() {
    assert_eq!(show(vec![String::from("bread"), String::from("milk")]), "bread, milk");
}

/// A single item has no comma
#[test]
fn one_item() {
    assert_eq!(show(vec![String::from("bread")]), "bread");
}

/// With no items, it says it is empty
#[test]
fn no_items() {
    assert_eq!(show(Vec::new()), "(empty)");
}
