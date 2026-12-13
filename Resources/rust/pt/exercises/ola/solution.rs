fn saudacao(nome: &str) -> String {
    format!("Olá, {nome}!")
}

fn main() {
    println!("{}", saudacao("Ferris"));
}
