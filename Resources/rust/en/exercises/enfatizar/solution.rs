fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

fn emphasize_twice(text: String) -> String {
    let text = emphasize(text);
    emphasize(text)
}

fn main() {
    println!("{}", emphasize_twice(String::from("wow")));
}
