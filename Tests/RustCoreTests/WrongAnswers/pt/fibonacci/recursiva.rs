// Correta, mas exponencial: o 50º não sai em 3 segundos.
fn fibonacci(n: u32) -> u64 {
    if n < 2 { n as u64 } else { fibonacci(n - 1) + fibonacci(n - 2) }
}

fn main() {}
