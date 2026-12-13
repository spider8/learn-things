fn main() {
    let cidade = String::from("Belém do Pará");
    let inicio = &cidade[..4];
    println!("{inicio}");
    let sigla = &cidade[..5];
    println!("{sigla}");
}
