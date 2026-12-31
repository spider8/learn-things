// Sombreia o texto aparado e devolve o número sem guardá-lo.
fn read_number(text: &str) -> i32 {
    let text = text.trim();
    text.parse().unwrap()
}
