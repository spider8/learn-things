// Esqueceu de tirar os espaços: o parse falha e o unwrap entra em pânico.
fn ler_numero(texto: &str) -> i32 {
    let texto: i32 = texto.parse().unwrap();
    texto
}
