fn area_retangulo(largura: u32, altura: u32) -> u32 {
    largura * altura
}

fn quadrado(x: i64) -> i64 {
    x * x
}

fn main() {
    println!("{} {}", area_retangulo(3, 4), quadrado(-5));
}
