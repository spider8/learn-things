const PASS_MARK: f64 = 6.0;

fn passed_count(grades: &[f64]) -> usize {
    grades.iter().filter(|g| **g >= PASS_MARK).count()
}

// Divides by the number of all grades, not just the passing ones.
fn passing_average(grades: &[f64]) -> Option<f64> {
    let sum: f64 = grades.iter().filter(|g| **g >= PASS_MARK).sum();
    if sum == 0.0 { None } else { Some(sum / grades.len() as f64) }
}

fn names_starting_with(names: &[&str], letter: char) -> Vec<String> {
    names
        .iter()
        .filter(|name| name.to_lowercase().starts_with(letter.to_ascii_lowercase()))
        .map(|name| name.to_uppercase())
        .collect()
}

fn main() {}
