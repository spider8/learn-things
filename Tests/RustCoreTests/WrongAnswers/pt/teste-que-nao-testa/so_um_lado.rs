fn verificar_desconto(f: fn(u32) -> u32) {
    assert_eq!(f(100), 90);
}

fn main() {
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 10 } else { preco });
    println!("ok");
}
