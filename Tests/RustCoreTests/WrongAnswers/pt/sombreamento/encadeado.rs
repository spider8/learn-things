// Tudo numa expressão só, sem nenhum let.
fn ler_numero(texto: &str) -> i32 {
    texto.trim().parse().unwrap()
}
