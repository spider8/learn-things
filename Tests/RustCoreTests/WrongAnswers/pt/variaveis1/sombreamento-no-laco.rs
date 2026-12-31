// Sombreamento dentro do laço: compila, mas o contador de fora nunca muda.
fn count_to(n: u32) -> u32 {
    let counter = 0;
    for _ in 0..n {
        let counter = counter + 1;
        let _ = counter;
    }
    counter
}
