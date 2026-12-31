use super::*;

/// Três acertos valem 30 pontos
#[test]
fn three_correct() {
    assert_eq!(points(3), 30);
}

/// Nenhum acerto vale zero
#[test]
fn none_correct() {
    assert_eq!(points(0), 0);
}

/// Gabaritar dá o bônus
#[test]
fn perfect_score_earns_bonus() {
    assert_eq!(points_with_bonus(8, 8), 85);
}

/// Errar uma tira o bônus
#[test]
fn one_wrong_no_bonus() {
    assert_eq!(points_with_bonus(7, 8), 70);
}

/// As constantes têm os valores do enunciado
#[test]
fn constants() {
    assert_eq!(POINTS_PER_ANSWER, 10);
    assert_eq!(PERFECT_BONUS, 5);
}
