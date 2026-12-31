fn record(score: &mut String, event: &str) {
    score.push_str(" | ");
    score.push_str(event);
}

fn game() -> String {
    let mut score = String::from("0 x 0");
    let second_half = &mut score;
    record(second_half, "1 x 1");
    score
}

fn main() {}
