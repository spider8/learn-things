// It works, but it counts positions by hand. Refactor it to go over the items
// without indexes: the tests stay the same.

fn sum_of_evens(values: &[i32]) -> i32 {
    let mut total = 0;
    for i in 0..values.len() {
        if values[i] % 2 == 0 {
            total += values[i];
        }
    }
    total
}

fn double_all(values: &mut Vec<i32>) {
    for i in 0..values.len() {
        values[i] *= 2;
    }
}

fn largest(values: &[i32]) -> Option<i32> {
    if values.len() == 0 {
        return None;
    }
    let mut m = values[0];
    for i in 1..values.len() {
        if values[i] > m {
            m = values[i];
        }
    }
    Some(m)
}

fn main() {
    let mut numbers = vec![3, 8, 5, 2];
    println!("{}", sum_of_evens(&numbers));
    double_all(&mut numbers);
    println!("{numbers:?} {:?}", largest(&numbers));
}
