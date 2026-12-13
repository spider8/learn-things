fn reverse(text: &str) -> String {
    let mut reversed = String::new();
    for c in text.chars().rev() {
        reversed.push(c);
    }
    reversed
}

fn is_palindrome(sentence: &str) -> bool {
    let mut letters = String::new();
    for c in sentence.chars() {
        if c != ' ' {
            letters.push_str(&c.to_lowercase().to_string());
        }
    }
    letters == reverse(&letters)
}

fn main() {
    println!("{}", reverse("café"));
    println!("{}", is_palindrome("Never odd or even"));
}
