fn verificar_faixa(f: fn(i32, i32, i32) -> i32) {
    assert_eq!(f(5, 0, 10), 5);
    assert_eq!(f(-2, 0, 10), 0);
    assert_eq!(f(15, 0, 10), 10);
    assert_eq!(f(-20, -10, -5), -10);
    assert_eq!(f(3, 7, 7), 7);
}

fn main() {
    verificar_faixa(|x, lo, hi| x.clamp(lo, hi));
    println!("ok");
}
