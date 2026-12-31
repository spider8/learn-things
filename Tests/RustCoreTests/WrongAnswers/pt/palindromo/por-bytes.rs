// Inverte os bytes e remonta: quebra as letras acentuadas.
fn reverse(text: &str) -> String {
    let mut bytes = text.as_bytes().to_vec();
    bytes.reverse();
    String::from_utf8_lossy(&bytes).to_string()
}

fn is_palindrome(sentence: &str) -> bool {
    let letters = sentence.replace(' ', "").to_lowercase();
    letters == reverse(&letters)
}

fn main() {}
