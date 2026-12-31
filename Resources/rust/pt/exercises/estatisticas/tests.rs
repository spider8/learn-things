use super::*;

/// Aprovado é nota 6 ou mais
#[test]
fn passed() {
    assert_eq!(passed_count(&[8.0, 5.5, 7.0, 9.5, 4.0]), 3);
    assert_eq!(passed_count(&[6.0, 5.9]), 1);
}

/// A média só dos aprovados
#[test]
fn average() {
    assert_eq!(passing_average(&[8.0, 5.5, 7.0, 9.0, 4.0]), Some(8.0));
}

/// Sem aprovados, sem média
#[test]
fn average_without_passing() {
    assert_eq!(passing_average(&[3.0, 5.0]), None);
    assert_eq!(passing_average(&[]), None);
}

/// Os nomes que começam com a letra, em maiúsculas e na ordem original
#[test]
fn names() {
    assert_eq!(names_starting_with(&["ana", "Beto", "alice", "caio"], 'a'), vec!["ANA", "ALICE"]);
}

/// A inicial não diferencia maiúsculas
#[test]
fn names_uppercase() {
    assert_eq!(names_starting_with(&["Bia", "bruno", "Carla"], 'B'), vec!["BIA", "BRUNO"]);
}

/// A inicial acentuada ignora maiúsculas e preserva o acento
#[test]
fn accented_initial() {
    for letter in ['Á', 'á'] {
        assert_eq!(names_starting_with(&["Álvaro", "", "Ana", "ágata"], letter), vec!["ÁLVARO", "ÁGATA"]);
    }
}

/// A nota 6.0 exata entra na média
#[test]
fn average_at_the_limit() {
    assert_eq!(passing_average(&[6.0, 9.0, 5.9]), Some(7.5));
}
