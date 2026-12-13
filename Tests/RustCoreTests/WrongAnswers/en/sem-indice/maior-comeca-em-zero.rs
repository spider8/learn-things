// No indexes, but the largest starts at zero: wrong when every number is negative.
fn sum_of_evens(values: &[i32]) -> i32 {
    let mut total = 0;
    for v in values {
        if v % 2 == 0 {
            total += v;
        }
    }
    total
}

fn double_all(values: &mut Vec<i32>) {
    for v in values {
        *v *= 2;
    }
}

fn largest(values: &[i32]) -> Option<i32> {
    let mut m = 0;
    for v in values {
        if *v > m {
            m = *v;
        }
    }
    if values.is_empty() { None } else { Some(m) }
}

fn main() {}
