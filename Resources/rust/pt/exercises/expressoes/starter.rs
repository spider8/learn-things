// Faça compilar sem usar return: a última expressão é o valor da função.

fn area_retangulo(largura: u32, altura: u32) -> u32 {
    largura * altura;
}

fn quadrado(x: i64) -> i64 {
    let y = x * x;
}

fn main() {
    println!("{} {}", area_retangulo(3, 4), quadrado(-5));
}
