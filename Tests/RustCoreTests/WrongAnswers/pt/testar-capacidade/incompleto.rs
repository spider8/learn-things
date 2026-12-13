fn verificar_capacidade(f: fn(usize, usize) -> bool) {
    assert!(f(9, 10));
    assert!(!f(11, 10));
}

fn main() {
    verificar_capacidade(|used, cap| used < cap);
    println!("ok");
}
