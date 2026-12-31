const PASS_MARK: f64 = 6.0;

fn passed_count(grades: &[f64]) -> usize {
    grades.iter().filter(|g| **g >= PASS_MARK).count()
}

fn passing_average(grades: &[f64]) -> Option<f64> {
    let passed: Vec<f64> = grades.iter().copied().filter(|g| *g >= PASS_MARK).collect();
    if passed.is_empty() {
        return None;
    }
    Some(passed.iter().sum::<f64>() / passed.len() as f64)
}

fn names_starting_with(names: &[&str], letter: char) -> Vec<String> {
    let initial = letter.to_lowercase().to_string();
    names
        .iter()
        .filter(|name| name.to_lowercase().starts_with(&initial))
        .map(|name| name.to_uppercase())
        .collect()
}

fn main() {
    let grades = [8.0, 5.5, 7.0, 9.5, 4.0];
    println!("{} {:?}", passed_count(&grades), passing_average(&grades));
    println!("{:?}", names_starting_with(&["ana", "Beto", "alice", "caio"], 'a'));
}
