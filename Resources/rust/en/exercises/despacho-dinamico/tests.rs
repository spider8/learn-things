use super::*;

/// Applies mixed rule types in order
#[test]
fn case_1() {
    let rules: Vec<Box<dyn Rule>> = vec![
        Box::new(PercentDiscount(10)),
        Box::new(FlatDiscount(500)),
    ];
    assert_eq!(apply_all(10_000, &rules), 8_500);
}

/// Never goes negative and caps percentage at 100
#[test]
fn case_2() {
    let rules: Vec<Box<dyn Rule>> = vec![Box::new(FlatDiscount(9999))];
    assert_eq!(apply_all(100, &rules), 0);
    let r2: Vec<Box<dyn Rule>> = vec![Box::new(PercentDiscount(150))];
    assert_eq!(apply_all(100, &r2), 0);
}

/// Accepts a caller-defined rule type
#[test]
fn case_3() {
    struct Half;
    impl Rule for Half { fn apply(&self, v: i64) -> i64 { v / 2 } }
    let rules: Vec<Box<dyn Rule>> = vec![Box::new(Half), Box::new(FlatDiscount(10))];
    assert_eq!(apply_all(100, &rules), 40);
}

/// The division rounds what is left to pay, not the discount
#[test]
fn case_4() {
    let rules: Vec<Box<dyn Rule>> = vec![Box::new(PercentDiscount(10))];
    assert_eq!(apply_all(99, &rules), 89);
}
