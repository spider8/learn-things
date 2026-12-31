#[derive(Debug, PartialEq, Clone, Copy)]
enum Light {
    Green,
    Yellow,
    Red,
}

impl Light {
    fn next(self) -> Light {
        match self {
            Light::Green => Light::Yellow,
            Light::Yellow => Light::Red,
            Light::Red => Light::Yellow,
        }
    }

    fn seconds(self) -> u32 {
        match self {
            Light::Green => 40,
            Light::Yellow => 5,
            Light::Red => 45,
        }
    }
}

fn main() {}
