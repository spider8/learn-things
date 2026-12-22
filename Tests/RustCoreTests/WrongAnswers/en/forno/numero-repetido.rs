// Uses the constant in the subtraction, but repeats the 40 in the comparison.
const BAKE_TIME: u32 = 40;
const MINUTES_PER_LAYER: u32 = 3;
fn minutes_left(in_oven: u32) -> u32 { if in_oven > 40 { 0 } else { BAKE_TIME - in_oven } }
fn prep_time(layers: u32) -> u32 { layers * MINUTES_PER_LAYER }
fn total_time(layers: u32, in_oven: u32) -> u32 { prep_time(layers) + in_oven }
