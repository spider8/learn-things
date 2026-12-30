fn media(valores: &[f64]) -> Option<f64> {
    if valores.is_empty() {
        return None;
    }
    let mut soma = 0.0;
    for v in valores {
        soma += v;
    }
    Some(soma / valores.len() as f64)
}

fn mediana(valores: &[i32]) -> Option<f64> {
    if valores.is_empty() {
        return None;
    }
    let mut ordenados = valores.to_vec();
    ordenados.sort();
    ordenados.dedup();
    let meio = ordenados.len() / 2;
    if ordenados.len() % 2 == 1 {
        Some(ordenados[meio] as f64)
    } else {
        Some((ordenados[meio - 1] as f64 + ordenados[meio] as f64) / 2.0)
    }
}

fn main() {
    println!("{:?}", media(&[7.0, 8.5, 9.0]));
    println!("{:?}", mediana(&[5, 1, 4, 2]));
}
