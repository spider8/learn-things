fn sum_of_squares(values: &[i32]) -> i32 {
    values.iter().map(|v| v * v).sum()
}

fn long_words(text: &str, min: usize) -> Vec<&str> {
    text.split_whitespace().filter(|w| w.chars().count() >= min).collect()
}

fn all_positive(values: &[i32]) -> bool {
    values.iter().all(|v| *v > 0)
}

fn main() {
    println!("{}", sum_of_squares(&[1, 2, 3]));
    println!("{:?}", long_words("a naïve robin sang in the willow", 5));
    println!("{}", all_positive(&[3, 1, 4]));
}
