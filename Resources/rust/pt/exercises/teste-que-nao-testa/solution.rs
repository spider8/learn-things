fn verificar_desconto(f: fn(u32) -> u32) {
    assert_eq!(f(200), 180);
    assert_eq!(f(100), 90);
    assert_eq!(f(99), 99);
}

fn main() {
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 10 } else { preco });
    println!("ok");
}
