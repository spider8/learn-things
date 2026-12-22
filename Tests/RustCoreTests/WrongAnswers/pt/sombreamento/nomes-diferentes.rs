// Um let para cada etapa, mas cada um com um nome: nada é sombreado.
fn ler_numero(texto: &str) -> i32 {
    let limpo = texto.trim();
    let numero: i32 = limpo.parse().unwrap();
    numero
}
