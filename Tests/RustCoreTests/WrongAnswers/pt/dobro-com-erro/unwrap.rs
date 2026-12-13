// Tira o ? e usa unwrap: compila, mas o main e os testes esperam um Result.
fn dobro(texto: &str) -> i32 {
    let n: i32 = texto.trim().parse().unwrap();
    n * 2
}

fn main() {}
