// Sem índices, mas o maior começa em zero: erra com só negativos.
fn soma_dos_pares(valores: &[i32]) -> i32 {
    let mut total = 0;
    for v in valores {
        if v % 2 == 0 {
            total += v;
        }
    }
    total
}

fn dobrar_todos(valores: &mut Vec<i32>) {
    for v in valores {
        *v *= 2;
    }
}

fn maior(valores: &[i32]) -> Option<i32> {
    let mut m = 0;
    for v in valores {
        if *v > m {
            m = *v;
        }
    }
    if valores.is_empty() { None } else { Some(m) }
}

fn main() {}
