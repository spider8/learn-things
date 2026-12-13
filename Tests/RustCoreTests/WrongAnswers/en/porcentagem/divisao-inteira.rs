// Integer division: 2 out of 3 gives 66, not 67.
fn percentage(part: u32, total: u32) -> u32 {
    if total == 0 { return 0; }
    part * 100 / total
}
