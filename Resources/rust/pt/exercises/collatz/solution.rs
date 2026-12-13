fn proximo(n: u64) -> u64 {
    if n % 2 == 0 { n / 2 } else { 3 * n + 1 }
}

fn passos(n: u64) -> u32 {
    let mut atual = n;
    let mut contagem = 0;
    while atual != 1 {
        atual = proximo(atual);
        contagem += 1;
    }
    contagem
}

fn main() {
    println!("6 → {}", proximo(6));
    println!("27 chega a 1 em {} passos", passos(27));
}
