use std::thread;

fn total_letters(phrases: Vec<String>) -> usize {
    let mut threads = Vec::new();
    for i in 0..phrases.len() {
        let phrases = phrases.clone();
        threads.push(thread::spawn(move || phrases[i].chars().count()));
    }
    threads.into_iter().map(|t| t.join().unwrap()).sum()
}

fn main() {
    let phrases = ["hello", "world"].map(String::from).to_vec();
    println!("{}", total_letters(phrases));
}
