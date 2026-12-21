// Charges the minimum fare for no trip at all.
fn fare(km: u16) -> (u32, u16) {
    let extra = km.saturating_sub(5);
    (300 + extra as u32 * 80, extra)
}

fn main() {}
