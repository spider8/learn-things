// Forgot to trim the spaces: parse fails and unwrap panics.
fn read_number(text: &str) -> i32 {
    let text: i32 = text.parse().unwrap();
    text
}
