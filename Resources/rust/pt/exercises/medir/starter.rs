// Implemente as duas funções. Elas recebem a posse dos textos.

fn measure(text: String) -> (String, usize) {
    (text, 0)
}

fn longer(a: String, b: String) -> String {
    a
}

fn main() {
    let (name, length) = measure(String::from("ferrugem"));
    println!("{name} tem {length} bytes");
    println!("{}", longer(String::from("sol"), String::from("chuva")));
}
