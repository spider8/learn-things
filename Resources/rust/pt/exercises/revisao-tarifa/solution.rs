fn tarifa(km: u16) -> (u32, u16) {
    if km == 0 { return (0, 0); }
    let extra = km.saturating_sub(5);
    (300 + extra as u32 * 80, extra)
}

fn main() {
    println!("{:?}", tarifa(8));
}
