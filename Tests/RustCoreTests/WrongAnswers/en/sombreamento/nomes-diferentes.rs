// A let for each stage, but each with its own name: nothing is shadowed.
fn read_number(text: &str) -> i32 {
    let trimmed = text.trim();
    let number: i32 = trimmed.parse().unwrap();
    number
}
