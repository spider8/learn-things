fn sum_of_squares(values: &[i32]) -> i32 {
    values.iter().map(|v| v * v).sum()
}

fn long_words(text: &str, min: usize) -> Vec<&str> {
    text.split_whitespace().filter(|w| w.chars().count() >= min).collect()
}

// any no lugar de all.
fn all_positive(values: &[i32]) -> bool {
    values.iter().any(|v| *v > 0)
}

fn main() {}
