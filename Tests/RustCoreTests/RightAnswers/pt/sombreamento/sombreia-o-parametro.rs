// O nome sombreado é o do próprio parâmetro.
fn ler_numero(texto: &str) -> i32 {
    let texto = texto.trim();
    let texto = texto.parse::<i32>().unwrap();
    texto
}
