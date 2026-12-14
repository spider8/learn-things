// f64 com .round(): 29 de 200 dá 14,499999999999998 e vira 14, não 15.
fn porcentagem(parte: u32, total: u32) -> u32 {
    if total == 0 {
        return 0;
    }
    (parte as f64 / total as f64 * 100.0).round() as u32
}
