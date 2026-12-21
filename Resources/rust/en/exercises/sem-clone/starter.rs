// This code works, but it copies the strings for no reason.
// Refactor it so it doesn't use .clone(): the tests already lend the sentence with &.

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
    format!("{words} words, the longest is \"{longest}\" in \"{text}\"")
}

fn main() {
    let sentence = String::from("borrowing costs less than copying");
    println!("{}", summary(sentence.clone()));
    println!("{sentence}");
}
