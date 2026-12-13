fn reverse(text: &str) -> String {
    let mut reversed = String::new();
    for c in text.chars().rev() {
        reversed.push(c);
    }
    reversed
}

fn is_palindrome(sentence: &str) -> bool {
    let letters = sentence.to_lowercase();
    letters == reverse(&letters)
}

fn main() {}
