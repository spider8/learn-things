struct Sentence<'a> {
    text: &'a str,
}

impl<'a> Sentence<'a> {
    fn new(text: &'a str) -> Sentence<'a> {
        Sentence { text }
    }

    // split(' ') deixa pedaços vazios onde há espaços seguidos.
    fn first_word(&self) -> &'a str {
        self.text.split(' ').next().unwrap_or("")
    }

    fn last_word(&self) -> &'a str {
        self.text.split(' ').last().unwrap_or("")
    }

    fn longest_word(&self) -> &'a str {
        let mut longest = "";
        for word in self.text.split(' ') {
            if word.chars().count() > longest.chars().count() {
                longest = word;
            }
        }
        longest
    }
}

fn main() {}
