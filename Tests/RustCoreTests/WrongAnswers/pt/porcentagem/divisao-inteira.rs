// Divisão inteira: 2 de 3 dá 66, não 67.
fn porcentagem(parte: u32, total: u32) -> u32 {
    if total == 0 { return 0; }
    parte * 100 / total
}
