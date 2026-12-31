// Faça compilar: os dois registros devem aparecer no placar, na ordem.

fn record(score: &mut String, event: &str) {
    score.push_str(" | ");
    score.push_str(event);
}

fn game() -> String {
    let mut score = String::from("0 x 0");
    let first_half = &mut score;
    let second_half = &mut score;
    record(first_half, "1 x 0");
    record(second_half, "1 x 1");
    score
}

fn main() {
    println!("{}", game());
}
