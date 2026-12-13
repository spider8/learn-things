// > instead of >=: a student with exactly 6 fails.
fn passed_count(grades: &[f64]) -> usize {
    grades.iter().filter(|g| **g > 6.0).count()
}

fn passing_average(grades: &[f64]) -> Option<f64> {
    let passed: Vec<f64> = grades.iter().copied().filter(|g| *g > 6.0).collect();
    if passed.is_empty() {
        return None;
    }
    Some(passed.iter().sum::<f64>() / passed.len() as f64)
}

fn names_starting_with(names: &[&str], letter: char) -> Vec<String> {
    names.iter().filter(|name| name.starts_with(letter)).map(|name| name.to_uppercase()).collect()
}

fn main() {}
