// Implement the methods. None of them copies text: they all return pieces of the sentence.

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
    let text = String::from("slow and steady wins the race");
    let s = Sentence::new(&text);
    println!("{} | {} | {}", s.first_word(), s.last_word(), s.longest_word());
}
