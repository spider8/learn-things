// Make it compile: ownership of the text has to come back from each call.

fn emphasize(mut text: String) -> String {
    text.push('!');
    text
}

fn emphasize_twice(text: String) -> String {
    emphasize(text);
    emphasize(text)
}

fn main() {
    println!("{}", emphasize_twice(String::from("wow")));
}
