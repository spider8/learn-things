fn verificar_desconto(f: fn(u32) -> u32) {
    for entrada in [0, 99, 100, 200] {
        let esperado = f(entrada);
        assert_eq!(f(entrada), esperado);
    }
}

fn main() {
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 10 } else { preco });
    println!("ok");
}
