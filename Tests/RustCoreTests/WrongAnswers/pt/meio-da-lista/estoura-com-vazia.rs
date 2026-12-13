fn soma(valores: &[i32]) -> i32 {
    let mut total = 0;
    for v in valores {
        total += v;
    }
    total
}

// Sem tratar listas curtas: len() - 1 estoura com zero itens.
fn sem_as_pontas(valores: &[i32]) -> &[i32] {
    &valores[1..valores.len() - 1]
}

fn main() {}
