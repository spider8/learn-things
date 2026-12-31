fn record(score: &mut String, event: &str) {
    score.push_str(" | ");
    score.push_str(event);
}

fn game() -> String {
    let mut score = String::from("0 x 0");
    record(&mut score, "1 x 0");
    record(&mut score, "1 x 1");
    score
}

fn main() {
    println!("{}", game());
}
