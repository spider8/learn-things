// Implement both functions. They take ownership of the strings.

fn measure(text: String) -> (String, usize) {
    (text, 0)
}

fn longer(a: String, b: String) -> String {
    a
}

fn main() {
    let (name, length) = measure(String::from("rustacean"));
    println!("{name} has {length} bytes");
    println!("{}", longer(String::from("sun"), String::from("rain")));
}
