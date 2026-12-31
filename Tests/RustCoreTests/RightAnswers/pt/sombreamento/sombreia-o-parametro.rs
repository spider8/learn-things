// O nome sombreado é o do próprio parâmetro.
fn read_number(text: &str) -> i32 {
    let text = text.trim();
    let text = text.parse::<i32>().unwrap();
    text
}
