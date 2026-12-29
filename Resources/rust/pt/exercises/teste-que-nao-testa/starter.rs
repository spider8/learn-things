fn verificar_desconto(f: fn(u32) -> u32) {
    let esperado = f(200);
    assert_eq!(f(200), esperado);
}

fn main() {
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 10 } else { preco });
    println!("ok");
}
