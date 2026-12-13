fn sum(values: &[i32]) -> i32 {
    let mut total = 0;
    for v in values {
        total += v;
    }
    total
}

// Short lists are not handled: len() - 1 overflows with zero items.
fn without_ends(values: &[i32]) -> &[i32] {
    &values[1..values.len() - 1]
}

fn main() {}
