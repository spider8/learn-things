fn verificar_retirada(f: fn(&mut Vec<i32>) -> Option<i32>) {
    let mut v = vec![10, 20];
    assert_eq!(f(&mut v), Some(20));
    assert_eq!(v, [10]);
    assert_eq!(f(&mut v), Some(10));
    assert!(v.is_empty());
    assert_eq!(f(&mut v), None);
    assert!(v.is_empty());
}

fn main() {
    verificar_retirada(|v| v.pop());
    println!("ok");
}
