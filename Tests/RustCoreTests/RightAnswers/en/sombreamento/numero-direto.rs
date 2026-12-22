// Shadows the trimmed text and returns the number without storing it.
fn read_number(text: &str) -> i32 {
    let text = text.trim();
    text.parse().unwrap()
}
