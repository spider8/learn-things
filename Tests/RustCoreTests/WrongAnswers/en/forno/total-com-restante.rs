// Added the time left instead of the time already spent.
const BAKE_TIME: u32 = 40;
const MINUTES_PER_LAYER: u32 = 3;
fn minutes_left(in_oven: u32) -> u32 { BAKE_TIME.saturating_sub(in_oven) }
fn prep_time(layers: u32) -> u32 { layers * MINUTES_PER_LAYER }
fn total_time(layers: u32, in_oven: u32) -> u32 { prep_time(layers) + minutes_left(in_oven) }
