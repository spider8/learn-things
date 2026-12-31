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
    for i in 0..values.iter().count() {
        if let Some(v) = values.get_mut(i) {
            *v *= 2;
        }
    }
}

fn largest(values: &[i32]) -> Option<i32> {
    let Some(&first) = values.first() else {
        return None;
    };
    let mut m = first;
    for v in values {
        if *v > m {
            m = *v;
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
