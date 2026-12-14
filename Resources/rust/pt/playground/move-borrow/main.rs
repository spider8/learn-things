fn tamanho(s: &String) -> usize {
    s.len()
}

fn main() {
    let a = String::from("ferrugem");
    let n = tamanho(&a); // empresta: a continua valendo
    let b = a;           // move: a deixa de valer
    println!("{b} tem {n} bytes");
    // println!("{a}"); // tire o comentário e leia o erro E0382
}
