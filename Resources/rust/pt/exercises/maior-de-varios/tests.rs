use super::*;

/// Um valor só é o maior deles
#[test]
fn single_value() {
    assert_eq!(largest!(7), 7);
}

/// O maior pode estar em qualquer lugar da lista
#[test]
fn any_position() {
    assert_eq!(largest!(9, 3, 4), 9);
    assert_eq!(largest!(3, 9, 4), 9);
    assert_eq!(largest!(3, 4, 9), 9);
}

/// Só números negativos também têm um maior
#[test]
fn negatives() {
    assert_eq!(largest!(-5, -2, -8), -2);
}

/// Cada argumento é calculado uma vez só
#[test]
fn computes_once() {
    let mut calls = 0;
    let mut count = |n: i32| {
        calls += 1;
        n
    };
    assert_eq!(largest!(count(1), count(3), count(2)), 3);
    assert_eq!(calls, 3);
}
