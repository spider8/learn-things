fn verificar_desconto(f: fn(u32) -> u32) {
    for (entrada, esperado) in [(0, 0), (99, 99), (100, 90), (1000, 900)] {
        assert_eq!(f(entrada), esperado, "entrada = {entrada}");
    }
}

fn main() {
    verificar_desconto(|preco| if preco >= 100 { preco - preco / 10 } else { preco });
    println!("ok");
}
