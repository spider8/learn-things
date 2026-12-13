// The color stops at 255 instead of wrapping around.
fn turn_up(volume: u8, step: u8) -> u8 { volume.saturating_add(step) }
fn turn_down(volume: u8, step: u8) -> u8 { volume.saturating_sub(step) }
fn next_color(color: u8) -> u8 { color.saturating_add(1) }
