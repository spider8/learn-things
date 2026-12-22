// Still changes the same variable instead of creating another one with let.
fn read_number(text: &str) -> i32 {
    let mut input = text;
    input = input.trim();
    input.parse().unwrap()
}
