// Faça compilar: leia o erro e siga o help.

fn greeting(name: &str) -> String {
    fromat!("Olá, {name}!")
}

fn main() {
    println!("{}", greeting("Ferris"));
}
