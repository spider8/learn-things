fn mean(values: &[f64]) -> Option<f64> {
    if values.is_empty() {
        return None;
    }
    let mut sum = 0.0;
    for v in values {
        sum += v;
    }
    Some(sum / values.len() as f64)
}

// Takes the middle one without sorting.
fn median(values: &[i32]) -> Option<f64> {
    if values.is_empty() {
        return None;
    }
    Some(values[values.len() / 2] as f64)
}

fn main() {}
