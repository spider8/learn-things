use super::*;

/// Troca elementos válidos inclusive tipos não-Copy
#[test]
fn case_1() {
    let mut v = vec![String::from("a"), String::from("b"), String::from("c")];
    assert!(safe_swap(&mut v, 0, 2));
    assert_eq!(v, ["c", "b", "a"]);
}

/// Mesmo índice dentro dos limites devolve true sem alterar
#[test]
fn case_2() {
    let mut v = [1, 2, 3];
    assert!(safe_swap(&mut v, 1, 1));
    assert_eq!(v, [1, 2, 3]);
}

/// Índice fora dos limites devolve false sem pânico
#[test]
fn case_3() {
    let mut v = [1, 2];
    assert!(!safe_swap(&mut v, 0, 2));
    assert!(!safe_swap(&mut v, 5, 1));
    assert!(!safe_swap(&mut v, 5, 5));
    assert_eq!(v, [1, 2]);
}

/// O último índice válido é o tamanho menos um, para `i` e para `j`
#[test]
fn case_4() {
    let mut v = [1, 2, 3];
    assert!(safe_swap(&mut v, 2, 0));
    assert_eq!(v, [3, 2, 1]);
    assert!(!safe_swap(&mut v, 3, 0));
    assert_eq!(v, [3, 2, 1]);
}
