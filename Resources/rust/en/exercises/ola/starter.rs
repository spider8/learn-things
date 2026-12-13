// Make it compile: read the error and follow the help.

fn greeting(name: &str) -> String {
    fromat!("Hello, {name}!")
}

fn main() {
    println!("{}", greeting("Ferris"));
}
