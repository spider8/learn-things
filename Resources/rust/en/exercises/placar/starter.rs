// Make it compile: both entries must show up in the score, in order.

fn record(score: &mut String, event: &str) {
    score.push_str(" | ");
    score.push_str(event);
}

fn game() -> String {
    let mut score = String::from("0-0");
    let first_half = &mut score;
    let second_half = &mut score;
    record(first_half, "1-0");
    record(second_half, "1-1");
    score
}

fn main() {
    println!("{}", game());
}
