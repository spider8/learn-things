fn sum(values: &[i32]) -> i32 {
    let mut total = 0;
    for v in values {
        total += v;
    }
    total
}

fn without_ends(values: &[i32]) -> &[i32] {
    if values.len() <= 2 {
        &values[..0]
    } else {
        &values[1..values.len() - 1]
    }
}

fn main() {
    let scores = [3, 7, 9, 4, 10];
    let middle = without_ends(&scores);
    println!("{middle:?} add up to {}", sum(middle));
}
