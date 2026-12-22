// All in a single expression, with no let at all.
fn read_number(text: &str) -> i32 {
    text.trim().parse().unwrap()
}
