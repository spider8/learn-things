// Tudo numa expressão só, sem nenhum let.
fn read_number(text: &str) -> i32 {
    text.trim().parse().unwrap()
}
