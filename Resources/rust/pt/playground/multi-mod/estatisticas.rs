pub fn media(valores: &[f64]) -> Option<f64> {
    if valores.is_empty() {
        return None;
    }
    Some(valores.iter().sum::<f64>() / valores.len() as f64)
}

pub fn extremos(valores: &[f64]) -> Option<(f64, f64)> {
    let primeiro = *valores.first()?;
    let (mut min, mut max) = (primeiro, primeiro);
    for &v in &valores[1..] {
        if v < min { min = v; }
        if v > max { max = v; }
    }
    Some((min, max))
}
