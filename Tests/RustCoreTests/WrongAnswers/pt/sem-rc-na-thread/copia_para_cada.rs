use std::thread;

fn total_de_letras(frases: Vec<String>) -> usize {
    let mut threads = Vec::new();
    for i in 0..frases.len() {
        let frases = frases.clone();
        threads.push(thread::spawn(move || frases[i].chars().count()));
    }
    threads.into_iter().map(|t| t.join().unwrap()).sum()
}

fn main() {
    let frases = ["olá", "mundo"].map(String::from).to_vec();
    println!("{}", total_de_letras(frases));
}
