fn longest<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    let outer = String::from("quite a long one");
    let result;
    {
        let inner = String::from("short");
        result = longest(&outer, &inner);
    }
    println!("{result}");
}
