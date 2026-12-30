use super::*;

/// Soma dos quadrados
#[test]
fn quadrados() {
    assert_eq!(soma_dos_quadrados(&[1, 2, 3]), 14);
    assert_eq!(soma_dos_quadrados(&[-2]), 4);
    assert_eq!(soma_dos_quadrados(&[]), 0);
}

/// Palavras com pelo menos o mínimo de letras, na ordem
#[test]
fn compridas() {
    assert_eq!(palavras_compridas("o sabiá cantou na palmeira", 5), vec!["sabiá", "cantou", "palmeira"]);
    assert!(palavras_compridas("a b c", 2).is_empty());
}

/// Todos maiores que zero
#[test]
fn positivos() {
    assert!(todos_positivos(&[3, 1, 4]));
    assert!(!todos_positivos(&[3, 0, 4]));
    assert!(!todos_positivos(&[-1]));
}

/// Lista vazia: não há nenhum que não seja positivo
#[test]
fn positivos_vazia() {
    assert!(todos_positivos(&[]));
}

/// Conta letras, e não bytes, e a quebra de linha também separa palavras
#[test]
fn compridas_em_letras() {
    assert_eq!(palavras_compridas("maçã verde", 5), vec!["verde"]);
    assert_eq!(palavras_compridas("devagar\nse vai", 3), vec!["devagar", "vai"]);
}
