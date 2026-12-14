use std::io::{self, BufRead};

fn main() {
    let mut lines = 0usize;
    let mut words = 0usize;
    for (i, line) in io::stdin().lock().lines().map_while(Result::ok).enumerate() {
        let text = line.trim();
        if text.is_empty() {
            continue;
        }
        lines += 1;
        words += text.split_whitespace().count();
        println!("{:>2}: {}", i + 1, text);
    }
    println!("---");
    println!("Non-empty lines: {lines} | Words: {words}");
}
