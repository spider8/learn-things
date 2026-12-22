// O mesmo contador, com while.
fn contar_ate(n: u32) -> u32 {
    let mut contador: u32 = 0;
    while contador < n {
        contador = contador + 1;
    }
    contador
}
