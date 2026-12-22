// Continua mudando a mesma variável, em vez de criar outra com let.
fn ler_numero(texto: &str) -> i32 {
    let mut entrada = texto;
    entrada = entrada.trim();
    entrada.parse().unwrap()
}
