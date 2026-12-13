// Sombreamento dentro do laço: compila, mas o contador de fora nunca muda.
fn contar_ate(n: u32) -> u32 {
    let contador = 0;
    for _ in 0..n {
        let contador = contador + 1;
        let _ = contador;
    }
    contador
}
