// Converts without rounding: 66.67 becomes 66.
fn percentage(part: u32, total: u32) -> u32 {
    if total == 0 { return 0; }
    (part as f64 / total as f64 * 100.0) as u32
}
