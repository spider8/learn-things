// The number takes the same name through a let-else.
fn read_number(text: &str) -> i32 {
    let input = text.trim();
    let Ok(input) = input.parse() else {
        panic!("?");
    };
    input
}
