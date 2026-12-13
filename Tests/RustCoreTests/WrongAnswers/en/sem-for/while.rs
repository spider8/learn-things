// Swaps for for while: the word is gone, but it is still a loop with helper variables.
fn sum_of_squares(values: &[i32]) -> i32 {
    let mut total = 0;
    let mut i = 0;
    while i < values.len() {
        total += values[i] * values[i];
        i += 1;
    }
    total
}

fn long_words(text: &str, min: usize) -> Vec<&str> {
    text.split_whitespace().filter(|w| w.len() >= min).collect()
}

fn all_positive(values: &[i32]) -> bool {
    values.iter().all(|v| *v > 0)
}

fn main() {}
