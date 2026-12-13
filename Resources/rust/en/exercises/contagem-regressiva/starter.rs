// Implement next so that Countdown counts from start down to 1, step at a time.

struct Countdown {
    current: u32,
    step: u32,
}

impl Countdown {
    fn new(start: u32, step: u32) -> Countdown {
        Countdown { current: start, step }
    }
}

impl Iterator for Countdown {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        None
    }
}

fn main() {
    let numbers: Vec<u32> = Countdown::new(10, 3).collect();
    println!("{numbers:?}");
}
