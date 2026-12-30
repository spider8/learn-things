use super::*;

/// Abrir, depositar e sacar
#[test]
fn caso_1() {
    let mut b = Banco::new();
    assert!(b.abrir("Ana"));
    let antes = b.historico().len();
    assert!(!b.abrir("Ana"));
    assert!(!b.abrir("   "));
    assert_eq!(b.depositar("Ana", 1000), Ok(1000));
    assert_eq!(b.sacar("Ana", 400), Ok(600));
    assert_eq!(b.saldo("Ana"), Some(600));
    assert_eq!(b.historico().len() - antes, 2);
}

/// Recusa valores zero ou negativos
#[test]
fn caso_2() {
    let mut b = Banco::new();
    b.abrir("Ana");
    assert_eq!(b.depositar("Ana", 0), Err(ErroBanco::ValorInvalido));
    assert_eq!(b.depositar("Ana", -50), Err(ErroBanco::ValorInvalido));
    assert_eq!(b.sacar("Ana", -50), Err(ErroBanco::ValorInvalido));
    assert_eq!(b.saldo("Ana"), Some(0));
}

/// Transferência válida atualiza as duas contas
#[test]
fn caso_3() {
    let mut b = Banco::new();
    b.abrir("Ana");
    b.abrir("Bia");
    let antes = b.historico().len();
    b.depositar("Ana", 1000).unwrap();
    assert_eq!(b.transferir("Ana", "Bia", 350), Ok(()));
    assert_eq!(b.saldo("Ana"), Some(650));
    assert_eq!(b.saldo("Bia"), Some(350));
    assert_eq!(b.historico().len() - antes, 2);
}

/// Transferência para conta inexistente não debita a origem
#[test]
fn caso_4() {
    let mut b = Banco::new();
    b.abrir("Ana");
    b.depositar("Ana", 500).unwrap();
    assert_eq!(b.transferir("Ana", "Fantasma", 200), Err(ErroBanco::ContaInexistente));
    assert_eq!(b.saldo("Ana"), Some(500));
    assert_eq!(b.transferir("Ana", "Ana", 100), Err(ErroBanco::MesmaConta));
    assert_eq!(b.saldo("Ana"), Some(500));
}

/// Saldo insuficiente mantém tudo intacto
#[test]
fn caso_5() {
    let mut b = Banco::new();
    b.abrir("Ana");
    b.abrir("Bia");
    let antes = b.historico().len();
    b.depositar("Ana", 100).unwrap();
    assert_eq!(b.transferir("Ana", "Bia", 150), Err(ErroBanco::SaldoInsuficiente));
    assert_eq!(b.saldo("Ana"), Some(100));
    assert_eq!(b.saldo("Bia"), Some(0));
    assert_eq!(b.historico().len() - antes, 1);
}

/// Crédito que passaria de i64::MAX devolve erro e não muda nada
#[test]
fn caso_6() {
    let mut b = Banco::new();
    b.abrir("Ana");
    b.abrir("Bia");
    let antes = b.historico().len();
    b.depositar("Ana", 1).unwrap();
    b.depositar("Bia", i64::MAX).unwrap();
    assert_eq!(b.transferir("Ana", "Bia", 1), Err(ErroBanco::Estouro));
    assert_eq!(b.depositar("Bia", 1), Err(ErroBanco::Estouro));
    assert_eq!(b.saldo("Ana"), Some(1));
    assert_eq!(b.saldo("Bia"), Some(i64::MAX));
    assert_eq!(b.historico().len() - antes, 2);
}

/// Saque e transferência seguem as mesmas regras, e uma recusa não muda nada
#[test]
fn caso_7() {
    let mut b = Banco::new();
    b.abrir("Ana");
    b.abrir("Bia");
    let antes = b.historico().len();
    b.depositar("Ana", 100).unwrap();
    b.depositar("Bia", 100).unwrap();
    assert_eq!(b.sacar("Ana", 101), Err(ErroBanco::SaldoInsuficiente));
    assert_eq!(b.sacar("Fantasma", 1), Err(ErroBanco::ContaInexistente));
    assert_eq!(b.depositar("Fantasma", 1), Err(ErroBanco::ContaInexistente));
    for centavos in [0, -50] {
        assert_eq!(b.transferir("Ana", "Bia", centavos), Err(ErroBanco::ValorInvalido));
    }
    assert_eq!((b.saldo("Ana"), b.saldo("Bia")), (Some(100), Some(100)));
    assert_eq!(b.historico().len() - antes, 2);
}

/// Dá para sacar o saldo inteiro, e zero não é saque
#[test]
fn caso_8() {
    let mut b = Banco::new();
    b.abrir("Ana");
    b.depositar("Ana", 100).unwrap();
    assert_eq!(b.sacar("Ana", 0), Err(ErroBanco::ValorInvalido));
    assert_eq!(b.sacar("Ana", 100), Ok(0));
}

/// Tentar abrir de novo uma conta não mexe no saldo dela
#[test]
fn caso_9() {
    let mut b = Banco::new();
    b.abrir("Ana");
    b.depositar("Ana", 100).unwrap();
    assert!(!b.abrir("Ana"));
    assert_eq!(b.saldo("Ana"), Some(100));
}

/// Uma transferência de uma conta que não foi aberta é recusada
#[test]
fn caso_10() {
    let mut b = Banco::new();
    b.abrir("Ana");
    assert_eq!(b.transferir("Fantasma", "Ana", 1), Err(ErroBanco::ContaInexistente));
    assert_eq!((b.saldo("Fantasma"), b.saldo("Ana")), (None, Some(0)));
}
