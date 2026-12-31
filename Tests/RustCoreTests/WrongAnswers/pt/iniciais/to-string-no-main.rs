// Muda o main em vez das assinaturas: os testes continuam sem compilar.
fn initials(name: &String) -> String {
    let mut result = String::new();
    for word in name.split_whitespace() {
        for letter in word.chars().take(1) {
            result.push(letter);
        }
    }
    result
}

fn word_count(text: &String) -> usize {
    text.split_whitespace().count()
}

fn main() {
    println!("{}", initials(&"Grace Hopper".to_string()));
    println!("{}", word_count(&"um dois".to_string()));
}
