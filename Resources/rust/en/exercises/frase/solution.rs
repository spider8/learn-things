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

    fn longest_word(&self) -> &'a str {
        let mut longest = "";
        for word in self.text.split_whitespace() {
            if word.chars().count() > longest.chars().count() {
                longest = word;
            }
        }
        longest
    }
}

fn main() {
    let text = String::from("slow and steady wins the race");
    let s = Sentence::new(&text);
    println!("{} | {} | {}", s.first_word(), s.last_word(), s.longest_word());
}
