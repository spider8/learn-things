fn soma(valores: &[i32]) -> i32 {
    let mut total = 0;
    for v in valores {
        total += v;
    }
    total
}

fn sem_as_pontas(valores: &[i32]) -> &[i32] {
    if valores.len() <= 2 {
        &valores[..0]
    } else {
        &valores[1..valores.len() - 1]
    }
}

fn main() {
    let notas = [3, 7, 9, 4, 10];
    let meio = sem_as_pontas(&notas);
    println!("{meio:?} somam {}", soma(meio));
}
