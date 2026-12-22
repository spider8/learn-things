// O número entra com o mesmo nome por um let-else.
fn ler_numero(texto: &str) -> i32 {
    let entrada = texto.trim();
    let Ok(entrada) = entrada.parse() else {
        panic!("?");
    };
    entrada
}
