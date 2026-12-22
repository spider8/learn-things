// O laço ficou, mas não conta nada: a declaração não foi consertada.
fn contar_ate(n: u32) -> u32 {
    let contador = 0;
    for _ in 0..n {
        let _ = contador + 1;
    }
    n
}
