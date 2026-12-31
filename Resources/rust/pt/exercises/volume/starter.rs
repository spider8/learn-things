// Implemente sem estourar: pare nos limites, ou dê a volta onde o enunciado pede.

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
