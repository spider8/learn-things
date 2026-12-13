fn proximo(n: u64) -> u64 {
    if n % 2 == 0 { n / 2 } else { 3 * n + 1 }
}

// Conta também o próprio número de partida.
fn passos(n: u64) -> u32 {
    let mut atual = n;
    let mut contagem = 1;
    while atual != 1 {
        atual = proximo(atual);
        contagem += 1;
    }
    contagem
}

fn main() {}
