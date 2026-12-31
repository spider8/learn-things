struct Countdown {
    current: u32,
    step: u32,
}

impl Countdown {
    fn new(start: u32, step: u32) -> Countdown {
        Countdown { current: start, step }
    }
}

// Avança antes de devolver: pula o primeiro número.
impl Iterator for Countdown {
    type Item = u32;

    fn next(&mut self) -> Option<u32> {
        self.current = self.current.saturating_sub(self.step);
        if self.current == 0 { None } else { Some(self.current) }
    }
}

fn main() {}
