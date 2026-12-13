// Wraps around on the volume too: 250 + 10 becomes 4.
fn turn_up(volume: u8, step: u8) -> u8 { volume.wrapping_add(step) }
fn turn_down(volume: u8, step: u8) -> u8 { volume.wrapping_sub(step) }
fn next_color(color: u8) -> u8 { color.wrapping_add(1) }
