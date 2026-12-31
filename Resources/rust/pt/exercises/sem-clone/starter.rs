// Este código funciona, mas copia os textos sem precisar.
// Refatore para não usar .clone(): os testes já emprestam a frase com &.

fn count_words(text: String) -> usize {
    text.split_whitespace().count()
}

fn longest_word(text: String) -> String {
    let mut longest = String::new();
    for word in text.split_whitespace() {
        if word.len() > longest.len() {
            longest = word.to_string();
        }
    }
    longest
}

fn summary(text: String) -> String {
    let words = count_words(text.clone());
    let longest = longest_word(text.clone());
    format!("{words} palavras, a maior é \"{longest}\" em \"{text}\"")
}

fn main() {
    let sentence = String::from("emprestar custa menos que copiar");
    println!("{}", summary(sentence.clone()));
    println!("{sentence}");
}
