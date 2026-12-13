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
    let meio = ordenados.len() / 2;
    if ordenados.len() % 2 == 1 {
        Some(ordenados[meio] as f64)
    } else {
        Some(((ordenados[meio - 1] + ordenados[meio]) / 2) as f64)
    }
}

fn main() {}
