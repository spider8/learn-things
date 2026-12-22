// The shadowed name is the parameter itself.
fn read_number(text: &str) -> i32 {
    let text = text.trim();
    let text = text.parse::<i32>().unwrap();
    text
}
