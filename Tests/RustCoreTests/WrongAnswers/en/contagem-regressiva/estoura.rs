struct Countdown {
    current: u32,
    step: u32,
}

impl Countdown {
    fn new(start: u32, step: u32) -> Countdown {
        Countdown { current: start, step }
    }
}

// Subtracts without saturating: with a step of 3 from 10, 1 - 3 overflows the u32.
impl Iterator for Countdown {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        if self.current == 0 {
            return None;
        }
        let value = self.current;
        self.current -= self.step;
        Some(value)
    }
}

fn main() {}
