fn soma(valores: &[i32]) -> i32 {
    let mut total = 0;
    for v in valores {
        total += v;
    }
    total
}

fn sem_as_pontas(valores: &[i32]) -> &[i32] {
    if valores.is_empty() { valores } else { &valores[1..] }
}

fn main() {}
