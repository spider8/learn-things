// Implement without overflowing: stop at the limits, or wrap around where the description says so.

fn turn_up(volume: u8, step: u8) -> u8 {
    volume + step
}

fn turn_down(volume: u8, step: u8) -> u8 {
    volume - step
}

fn next_color(color: u8) -> u8 {
    color + 1
}

fn main() {
    println!("{}", turn_up(250, 10));
}
