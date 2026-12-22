// Sombreia o texto aparado e devolve o número sem guardá-lo.
fn ler_numero(texto: &str) -> i32 {
    let texto = texto.trim();
    texto.parse().unwrap()
}
