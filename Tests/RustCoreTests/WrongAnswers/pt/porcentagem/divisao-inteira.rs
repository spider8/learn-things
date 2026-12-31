// Divisão inteira: 2 de 3 dá 66, não 67.
fn percentage(part: u32, total: u32) -> u32 {
    if total == 0 { return 0; }
    part * 100 / total
}
