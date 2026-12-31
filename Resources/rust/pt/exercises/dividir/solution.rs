fn divide(a: i32, b: i32) -> Option<i32> {
    if b == 0 { None } else { Some(a / b) }
}

fn add(a: Option<i32>, b: Option<i32>) -> Option<i32> {
    match (a, b) {
        (Some(x), Some(y)) => Some(x + y),
        _ => None,
    }
}

fn or_zero(value: Option<i32>) -> i32 {
    value.unwrap_or(0)
}

fn main() {
    println!("{:?} {:?}", divide(10, 3), divide(1, 0));
    println!("{:?}", add(divide(10, 2), divide(9, 3)));
    println!("{}", or_zero(divide(1, 0)));
}
