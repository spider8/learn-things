use super::*;

/// Devolve Pending N vezes antes de Ready
#[test]
fn caso_1() {
    assert_eq!(rodar_contando(Espera { restantes: 3, valor: 99 }), (99, 4));
    assert_eq!(rodar_contando(Espera { restantes: 0, valor: 7 }), (7, 1));
}

/// Funciona com qualquer async fn
#[test]
fn caso_2() {
    async fn calc() -> i32 {
        let a = Espera { restantes: 2, valor: 20 }.await;
        let b = Espera { restantes: 1, valor: 22 }.await;
        a + b
    }
    assert_eq!(rodar_contando(calc()), (42, 4));
}
