fn reverse(text: &str) -> String {
    let mut reversed = String::new();
    for c in text.chars().rev() {
        reversed.push(c);
    }
    reversed
}

fn is_palindrome(sentence: &str) -> bool {
    let letters: Vec<u8> = sentence.to_lowercase().bytes().filter(|b| *b != b' ').collect();
    letters.iter().eq(letters.iter().rev())
}

fn main() {
    println!("{}", reverse("café"));
    println!("{}", is_palindrome("Never odd or even"));
}
