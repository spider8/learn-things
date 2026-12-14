use std::fs;
use std::path::PathBuf;

fn main() {
    let base = std::env::temp_dir().join(format!("learnrust-par-{}", std::process::id()));
    let _ = fs::create_dir_all(&base);
    let samples = [
        ("alpha.txt", "fast safe rust\nsecond line"),
        ("beta.txt", "threads channels mutex arc"),
        ("gamma.txt", "one\ntwo\nthree\nfour"),
        ("delta.txt", "parallel processing with join"),
    ];
    let mut paths: Vec<PathBuf> = Vec::new();
    for (name, body) in samples {
        let p = base.join(name);
        fs::write(&p, body).unwrap();
        paths.push(p);
    }
    let stats = playground::process_files(paths, 2);
    for s in &stats {
        println!("{:<10} lines={:<2} words={:<2} bytes={}", s.name, s.lines, s.words, s.bytes);
    }
    let total_words: usize = stats.iter().map(|s| s.words).sum();
    println!("Total words: {total_words}");
    let _ = fs::remove_dir_all(&base);
}
