// Cobra a tarifa mínima de quem não viajou.
fn tarifa(km: u16) -> (u32, u16) {
    let extra = km.saturating_sub(5);
    (300 + extra as u32 * 80, extra)
}

fn main() {}
