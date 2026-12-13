fn measure(text: String) -> (String, usize) {
    let length = text.len();
    (text, length)
}

fn longer(a: String, b: String) -> String {
    if b.len() > a.len() { b } else { a }
}

fn main() {
    let (name, length) = measure(String::from("rustacean"));
    println!("{name} has {length} bytes");
    println!("{}", longer(String::from("sun"), String::from("rain")));
}
