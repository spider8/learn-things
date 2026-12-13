use super::*;

/// Três acertos valem 30 pontos
#[test]
fn tres_acertos() {
    assert_eq!(pontos(3), 30);
}

/// Nenhum acerto vale zero
#[test]
fn nenhum_acerto() {
    assert_eq!(pontos(0), 0);
}

/// Gabaritar dá o bônus
#[test]
fn gabarito_da_bonus() {
    assert_eq!(pontos_com_bonus(8, 8), 85);
}

/// Errar uma tira o bônus
#[test]
fn sem_gabarito_sem_bonus() {
    assert_eq!(pontos_com_bonus(7, 8), 70);
}

/// As constantes têm os valores do enunciado
#[test]
fn constantes() {
    assert_eq!(PONTOS_POR_ACERTO, 10);
    assert_eq!(BONUS_GABARITO, 5);
}
