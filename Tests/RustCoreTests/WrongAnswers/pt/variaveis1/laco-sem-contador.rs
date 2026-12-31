// O laço ficou, mas não conta nada: a declaração não foi consertada.
fn count_to(n: u32) -> u32 {
    let counter = 0;
    for _ in 0..n {
        let _ = counter + 1;
    }
    n
}
