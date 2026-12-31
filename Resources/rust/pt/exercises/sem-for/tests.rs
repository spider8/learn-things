use super::*;

/// Soma dos quadrados
#[test]
fn squares() {
    assert_eq!(sum_of_squares(&[1, 2, 3]), 14);
    assert_eq!(sum_of_squares(&[-2]), 4);
    assert_eq!(sum_of_squares(&[]), 0);
}

/// Palavras com pelo menos o mínimo de letras, na ordem
#[test]
fn long() {
    assert_eq!(long_words("o sabiá cantou na palmeira", 5), vec!["sabiá", "cantou", "palmeira"]);
    assert!(long_words("a b c", 2).is_empty());
}

/// Todos maiores que zero
#[test]
fn positive() {
    assert!(all_positive(&[3, 1, 4]));
    assert!(!all_positive(&[3, 0, 4]));
    assert!(!all_positive(&[-1]));
}

/// Lista vazia: não há nenhum que não seja positivo
#[test]
fn positive_empty() {
    assert!(all_positive(&[]));
}

/// Conta letras, e não bytes, e a quebra de linha também separa palavras
#[test]
fn long_in_letters() {
    assert_eq!(long_words("maçã verde", 5), vec!["verde"]);
    assert_eq!(long_words("devagar\nse vai", 3), vec!["devagar", "vai"]);
}
