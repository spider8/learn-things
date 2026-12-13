use super::*;

/// Uma porta comum
#[test]
fn porta_valida() {
    assert_eq!(ler_porta("8080"), Ok(8080));
    assert_eq!(ler_porta("1024"), Ok(1024));
}

/// Espaços em volta não atrapalham
#[test]
fn com_espacos() {
    assert_eq!(ler_porta("  3000\n"), Ok(3000));
}

/// Texto vazio, ou só espaços, é Vazia
#[test]
fn vazia() {
    assert_eq!(ler_porta(""), Err(ErroDePorta::Vazia));
    assert_eq!(ler_porta("   "), Err(ErroDePorta::Vazia));
}

/// Texto que não é número, ou número grande demais para u16
#[test]
fn nao_numero() {
    assert_eq!(ler_porta("http"), Err(ErroDePorta::NaoNumero));
    assert_eq!(ler_porta("70000"), Err(ErroDePorta::NaoNumero));
    assert_eq!(ler_porta("-1"), Err(ErroDePorta::NaoNumero));
}

/// Abaixo de 1024 é reservada, e o erro diz qual
#[test]
fn reservada() {
    assert_eq!(ler_porta("22"), Err(ErroDePorta::Reservada(22)));
    assert_eq!(ler_porta("1023"), Err(ErroDePorta::Reservada(1023)));
    assert_eq!(ler_porta("0"), Err(ErroDePorta::Reservada(0)));
}
