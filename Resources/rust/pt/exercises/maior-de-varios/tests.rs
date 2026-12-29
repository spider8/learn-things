use super::*;

/// Um valor só é o maior deles
#[test]
fn um_valor() {
    assert_eq!(maior!(7), 7);
}

/// O maior pode estar em qualquer lugar da lista
#[test]
fn em_qualquer_posicao() {
    assert_eq!(maior!(9, 3, 4), 9);
    assert_eq!(maior!(3, 9, 4), 9);
    assert_eq!(maior!(3, 4, 9), 9);
}

/// Só números negativos também têm um maior
#[test]
fn negativos() {
    assert_eq!(maior!(-5, -2, -8), -2);
}

/// Cada argumento é calculado uma vez só
#[test]
fn calcula_uma_vez() {
    let mut chamadas = 0;
    let mut contar = |n: i32| {
        chamadas += 1;
        n
    };
    assert_eq!(maior!(contar(1), contar(3), contar(2)), 3);
    assert_eq!(chamadas, 3);
}
