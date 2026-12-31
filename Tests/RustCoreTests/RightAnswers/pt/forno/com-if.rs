// Compara antes de subtrair, e o total faz a própria conta.
const BAKE_TIME: u32 = 40;
const MINUTES_PER_LAYER: u32 = 3;
fn minutes_left(in_oven: u32) -> u32 {
    if in_oven >= BAKE_TIME {
        0
    } else {
        BAKE_TIME - in_oven
    }
}
fn prep_time(layers: u32) -> u32 {
    MINUTES_PER_LAYER * layers
}
fn total_time(layers: u32, in_oven: u32) -> u32 {
    MINUTES_PER_LAYER * layers + in_oven
}
fn main() {
    println!("{} {}", minutes_left(40), total_time(3, 40));
}
