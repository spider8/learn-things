// Tipos certos, valor errado.
const POINTS_PER_ANSWER: u32 = 10;
const PERFECT_BONUS: u32 = 50;
fn points(correct: u32) -> u32 { correct * POINTS_PER_ANSWER }
fn points_with_bonus(correct: u32, questions: u32) -> u32 {
    if correct == questions { points(correct) + PERFECT_BONUS } else { points(correct) }
}
