// f64 with .round(): 29 out of 200 gives 14.499999999999998 and becomes 14, not 15.
fn percentage(part: u32, total: u32) -> u32 {
    if total == 0 {
        return 0;
    }
    (part as f64 / total as f64 * 100.0).round() as u32
}
