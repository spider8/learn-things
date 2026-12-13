fn main() {
    let ponto = (3, 4);
    let outro = ponto;
    let ficha = (String::from("Ana"), 31);
    let copia = ficha;
    println!("{} {} {}", ponto.0, outro.1, ficha.1);
    println!("{}", copia.0);
}
