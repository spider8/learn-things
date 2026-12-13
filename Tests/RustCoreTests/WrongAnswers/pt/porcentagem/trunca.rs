// Converte sem arredondar: 66,67 vira 66.
fn porcentagem(parte: u32, total: u32) -> u32 {
    if total == 0 { return 0; }
    (parte as f64 / total as f64 * 100.0) as u32
}
