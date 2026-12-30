use super::*;

/// Aprovado é nota 6 ou mais
#[test]
fn aprovados() {
    assert_eq!(total_aprovados(&[8.0, 5.5, 7.0, 9.5, 4.0]), 3);
    assert_eq!(total_aprovados(&[6.0, 5.9]), 1);
}

/// A média só dos aprovados
#[test]
fn media() {
    assert_eq!(media_dos_aprovados(&[8.0, 5.5, 7.0, 9.0, 4.0]), Some(8.0));
}

/// Sem aprovados, sem média
#[test]
fn media_sem_aprovados() {
    assert_eq!(media_dos_aprovados(&[3.0, 5.0]), None);
    assert_eq!(media_dos_aprovados(&[]), None);
}

/// Os nomes que começam com a letra, em maiúsculas e na ordem original
#[test]
fn nomes() {
    assert_eq!(nomes_com_inicial(&["ana", "Beto", "alice", "caio"], 'a'), vec!["ANA", "ALICE"]);
}

/// A inicial não diferencia maiúsculas
#[test]
fn nomes_maiuscula() {
    assert_eq!(nomes_com_inicial(&["Bia", "bruno", "Carla"], 'B'), vec!["BIA", "BRUNO"]);
}

/// A inicial acentuada ignora maiúsculas e preserva o acento
#[test]
fn inicial_acentuada() {
    for letra in ['Á', 'á'] {
        assert_eq!(nomes_com_inicial(&["Álvaro", "", "Ana", "ágata"], letra), vec!["ÁLVARO", "ÁGATA"]);
    }
}

/// A nota 6.0 exata entra na média
#[test]
fn media_no_limite() {
    assert_eq!(media_dos_aprovados(&[6.0, 9.0, 5.9]), Some(7.5));
}
