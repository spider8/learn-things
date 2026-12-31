fn greeting(name: &str) -> String {
    format!("Olá, {name}!")
}

fn main() {
    println!("{}", greeting("Ferris"));
}
