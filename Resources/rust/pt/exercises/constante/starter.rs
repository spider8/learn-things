// Faça compilar: constantes precisam do tipo escrito.

const PONTOS_POR_ACERTO = 10;
const BONUS_GABARITO = 5;

fn pontos(acertos: u32) -> u32 {
    acertos * PONTOS_POR_ACERTO
}

fn pontos_com_bonus(acertos: u32, perguntas: u32) -> u32 {
    if acertos == perguntas {
        pontos(acertos) + BONUS_GABARITO
    } else {
        pontos(acertos)
    }
}

fn main() {
    println!("{}", pontos_com_bonus(10, 10));
}
