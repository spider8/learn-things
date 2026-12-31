fn sum(values: &[i32]) -> i32 {
    let mut total = 0;
    for v in values {
        total += v;
    }
    total
}

// Sem tratar listas curtas: len() - 1 estoura com zero itens.
fn without_ends(values: &[i32]) -> &[i32] {
    &values[1..values.len() - 1]
}

fn main() {}
