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
    for i in 0..valores.iter().count() {
        if let Some(v) = valores.get_mut(i) {
            *v *= 2;
        }
    }
}

fn maior(valores: &[i32]) -> Option<i32> {
    let Some(&primeiro) = valores.first() else {
        return None;
    };
    let mut m = primeiro;
    for v in valores {
        if *v > m {
            m = *v;
        }
    }
    Some(m)
}

fn main() {
    let mut numeros = vec![3, 8, 5, 2];
    println!("{}", soma_dos_pares(&numeros));
    dobrar_todos(&mut numeros);
    println!("{numeros:?} {:?}", maior(&numeros));
}
