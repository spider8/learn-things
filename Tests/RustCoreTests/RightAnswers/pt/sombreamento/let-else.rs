// O número entra com o mesmo nome por um let-else.
fn read_number(text: &str) -> i32 {
    let input = text.trim();
    let Ok(input) = input.parse() else {
        panic!("?");
    };
    input
}
