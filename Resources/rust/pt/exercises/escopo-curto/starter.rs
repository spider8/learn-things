fn longest<'a>(a: &'a str, b: &'a str) -> &'a str {
    if a.len() >= b.len() { a } else { b }
}

fn main() {
    let outer = String::from("bem comprida");
    let result;
    {
        let inner = String::from("curta");
        result = longest(&outer, &inner);
    }
    println!("{result}");
}
