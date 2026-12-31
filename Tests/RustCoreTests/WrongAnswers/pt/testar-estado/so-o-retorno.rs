fn check_pop(f: fn(&mut Vec<i32>) -> Option<i32>) {
    let mut v = vec![10, 20];
    assert_eq!(f(&mut v), Some(20));
    assert_eq!(f(&mut v), Some(10));
    assert_eq!(f(&mut v), None);
}

fn main() {
    check_pop(|v| v.pop());
    println!("ok");
}
