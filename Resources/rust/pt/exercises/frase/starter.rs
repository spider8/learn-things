// Implemente os métodos. Nenhum copia texto: todos devolvem pedaços da frase.

struct Sentence<'a> {
    text: &'a str,
}

impl<'a> Sentence<'a> {
    fn new(text: &'a str) -> Sentence<'a> {
        Sentence { text }
    }

    fn first_word(&self) -> &'a str {
        ""
    }

    fn last_word(&self) -> &'a str {
        ""
    }

    fn longest_word(&self) -> &'a str {
        ""
    }
}

fn main() {
    let text = String::from("quem tem pressa come cru");
    let s = Sentence::new(&text);
    println!("{} | {} | {}", s.first_word(), s.last_word(), s.longest_word());
}
