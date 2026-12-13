// Tipos certos, valor errado.
const PONTOS_POR_ACERTO: u32 = 10;
const BONUS_GABARITO: u32 = 50;
fn pontos(acertos: u32) -> u32 { acertos * PONTOS_POR_ACERTO }
fn pontos_com_bonus(acertos: u32, perguntas: u32) -> u32 {
    if acertos == perguntas { pontos(acertos) + BONUS_GABARITO } else { pontos(acertos) }
}
