fn sum(values: &[i32]) -> i32 {
    let mut total = 0;
    for v in values {
        total += v;
    }
    total
}

fn without_ends(values: &[i32]) -> &[i32] {
    if values.is_empty() { values } else { &values[1..] }
}

fn main() {}
