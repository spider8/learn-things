// Multiplica em u16: uma viagem longa estoura.
fn tarifa(km: u16) -> (u32, u16) {
    if km == 0 { return (0, 0); }
    let extra = km.saturating_sub(5);
    ((300 + extra * 80) as u32, extra)
}

fn main() {}
