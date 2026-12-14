pub fn mean(values: &[f64]) -> Option<f64> {
    if values.is_empty() {
        return None;
    }
    Some(values.iter().sum::<f64>() / values.len() as f64)
}

pub fn bounds(values: &[f64]) -> Option<(f64, f64)> {
    let first = *values.first()?;
    let (mut min, mut max) = (first, first);
    for &v in &values[1..] {
        if v < min { min = v; }
        if v > max { max = v; }
    }
    Some((min, max))
}
