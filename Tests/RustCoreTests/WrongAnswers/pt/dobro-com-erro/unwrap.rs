// Tira o ? e usa unwrap: compila, mas o main e os testes esperam um Result.
fn double(text: &str) -> i32 {
    let n: i32 = text.trim().parse().unwrap();
    n * 2
}

fn main() {}
