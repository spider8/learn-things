// Faça compilar: leia o erro e siga o help.

fn saudacao(nome: &str) -> String {
    fromat!("Olá, {nome}!")
}

fn main() {
    println!("{}", saudacao("Ferris"));
}
