// O mesmo contador, com loop e break.
fn contar_ate(n: u32) -> u32 {
    let mut contador = 0;
    loop {
        if contador == n {
            break contador;
        }
        contador += 1;
    }
}
