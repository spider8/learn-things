fn verificar_desconto(f: fn(u32) -> u32) {
    assert_eq!(f(200), 180);
    assert_eq!(f(50), 50);
}

fn main() {
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 10 } else { preco });
    println!("ok");
}
