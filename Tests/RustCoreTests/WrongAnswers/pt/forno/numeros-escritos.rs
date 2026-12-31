// 40 e 3 escritos à mão: as constantes BAKE_TIME e MINUTES_PER_LAYER sobram.
const BAKE_TIME: u32 = 40;
const MINUTES_PER_LAYER: u32 = 3;
fn minutes_left(in_oven: u32) -> u32 { 40u32.saturating_sub(in_oven) }
fn prep_time(layers: u32) -> u32 { layers * 3 }
fn total_time(layers: u32, in_oven: u32) -> u32 { prep_time(layers) + in_oven }
