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

// Pega o do meio sem ordenar.
fn mediana(valores: &[i32]) -> Option<f64> {
    if valores.is_empty() {
        return None;
    }
    Some(valores[valores.len() / 2] as f64)
}

fn main() {}
