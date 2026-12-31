// Implemente com iteradores: iter, filter, map, sum, count, max_by...

fn passed_count(grades: &[f64]) -> usize {
    0
}

fn passing_average(grades: &[f64]) -> Option<f64> {
    None
}

fn names_starting_with(names: &[&str], letter: char) -> Vec<String> {
    Vec::new()
}

fn main() {
    let grades = [8.0, 5.5, 7.0, 9.5, 4.0];
    println!("{} {:?}", passed_count(&grades), passing_average(&grades));
    println!("{:?}", names_starting_with(&["ana", "Beto", "alice", "caio"], 'a'));
}
