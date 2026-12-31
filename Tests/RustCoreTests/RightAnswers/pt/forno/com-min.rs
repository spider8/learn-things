// Limita o tempo de forno, e o preparo reaproveita o total.
const BAKE_TIME: u32 = 40;
const MINUTES_PER_LAYER: u32 = 3;
fn minutes_left(in_oven: u32) -> u32 {
    BAKE_TIME - in_oven.min(BAKE_TIME)
}
fn prep_time(layers: u32) -> u32 {
    total_time(layers, 0)
}
fn total_time(layers: u32, in_oven: u32) -> u32 {
    layers * MINUTES_PER_LAYER + in_oven
}
fn main() {
    for layers in 3..5 {
        println!("{}", prep_time(layers));
    }
}
