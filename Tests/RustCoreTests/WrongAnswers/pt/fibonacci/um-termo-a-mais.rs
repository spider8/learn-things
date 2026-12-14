// Calcula um termo além do pedido: no 93º, esse termo estoura o u64.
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

fn main() {}
