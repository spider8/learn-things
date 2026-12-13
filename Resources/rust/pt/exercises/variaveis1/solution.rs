fn contar_ate(n: u32) -> u32 {
    let mut contador = 0;
    for _ in 0..n {
        contador += 1;
    }
    contador
}

fn main() {
    println!("{}", contar_ate(3));
}
