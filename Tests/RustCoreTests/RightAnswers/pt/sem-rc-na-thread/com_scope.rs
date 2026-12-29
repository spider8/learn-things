use std::thread;

fn total_de_letras(frases: Vec<String>) -> usize {
    thread::scope(|s| {
        let threads: Vec<_> = frases.iter().map(|p| s.spawn(|| p.chars().count())).collect();
        threads.into_iter().map(|t| t.join().unwrap()).sum()
    })
}

fn main() {
    let frases = ["olá", "mundo"].map(String::from).to_vec();
    println!("{}", total_de_letras(frases));
}
