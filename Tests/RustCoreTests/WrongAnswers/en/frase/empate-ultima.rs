struct Sentence<'a> {
    text: &'a str,
}

impl<'a> Sentence<'a> {
    fn new(text: &'a str) -> Sentence<'a> {
        Sentence { text }
    }

    fn first_word(&self) -> &'a str {
        self.text.split_whitespace().next().unwrap_or("")
    }

    fn last_word(&self) -> &'a str {
        self.text.split_whitespace().last().unwrap_or("")
    }

    // >= replaces on a tie and keeps the last one.
    fn longest_word(&self) -> &'a str {
        let mut longest = "";
        for word in self.text.split_whitespace() {
            if word.chars().count() >= longest.chars().count() {
                longest = word;
            }
        }
        longest
    }
}

fn main() {}
