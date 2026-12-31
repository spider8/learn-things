// Um let para cada etapa, mas cada um com um nome: nada é sombreado.
fn read_number(text: &str) -> i32 {
    let trimmed = text.trim();
    let number: i32 = trimmed.parse().unwrap();
    number
}
