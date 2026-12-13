fn fibonacci(n: u32) -> u64 {
    let mut anterior = 0;
    let mut atual = 1;
    for _ in 0..n {
        let proximo = anterior + atual;
        anterior = atual;
        atual = proximo;
    }
    anterior
}

fn main() {
    for n in 0..=10 {
        print!("{} ", fibonacci(n));
    }
    println!();
}
