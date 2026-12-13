fn main() {
    let mut pontos = 0;
    let total = loop {
        pontos += 3;
        if pontos > 10 {
            break pontos * 2;
        }
    };
    println!("{total}");
}
