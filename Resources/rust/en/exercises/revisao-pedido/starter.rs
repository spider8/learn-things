fn order(s: &str) -> Result<(&str, u16), &'static str> {
    Err("format")
}

fn main() {
    println!("{:?}", order("kiwi:3"));
}
