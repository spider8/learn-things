fn fibonacci(n: u32) -> u64 {
    if n == 0 {
        return 0;
    }
    let mut anterior = 0;
    let mut atual = 1;
    for _ in 1..n {
        let proximo = anterior + atual;
        anterior = atual;
        atual = proximo;
    }
    atual
}

fn main() {
    for n in 0..=10 {
        print!("{} ", fibonacci(n));
    }
    println!();
}
