use std::thread;

fn total_letters(phrases: Vec<String>) -> usize {
    thread::scope(|s| {
        let threads: Vec<_> = phrases
            .iter()
            .map(|p| s.spawn(|| p.chars().count()))
            .collect();
        threads.into_iter().map(|t| t.join().unwrap()).sum()
    })
}

fn main() {
    let phrases = ["olá", "mundo"].map(String::from).to_vec();
    println!("{}", total_letters(phrases));
}
