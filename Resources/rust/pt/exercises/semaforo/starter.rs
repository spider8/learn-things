// Implemente os dois métodos com match.

#[derive(Debug, PartialEq, Clone, Copy)]
enum Light {
    Green,
    Yellow,
    Red,
}

impl Light {
    fn next(self) -> Light {
        self
    }

    fn seconds(self) -> u32 {
        0
    }
}

fn main() {
    let mut light = Light::Green;
    for _ in 0..4 {
        println!("{light:?} por {}s", light.seconds());
        light = light.next();
    }
}
