fn measure(text: String) -> (String, usize) {
    let length = text.len();
    (text, length)
}

fn longer(a: String, b: String) -> String {
    if b.len() > a.len() { b } else { a }
}

fn main() {
    let (name, length) = measure(String::from("ferrugem"));
    println!("{name} tem {length} bytes");
    println!("{}", longer(String::from("sol"), String::from("chuva")));
}
