// Implement both functions. Neither of them copies the items.

fn sum(values: &[i32]) -> i32 {
    0
}

fn without_ends(values: &[i32]) -> &[i32] {
    values
}

fn main() {
    let scores = [3, 7, 9, 4, 10];
    let middle = without_ends(&scores);
    println!("{middle:?} add up to {}", sum(middle));
}
