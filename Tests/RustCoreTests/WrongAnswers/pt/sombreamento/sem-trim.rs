// Esqueceu de tirar os espaços: o parse falha e o unwrap entra em pânico.
fn read_number(text: &str) -> i32 {
    let text: i32 = text.parse().unwrap();
    text
}
