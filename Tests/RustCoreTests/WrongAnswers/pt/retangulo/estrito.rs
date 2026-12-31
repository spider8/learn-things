#[derive(Debug, PartialEq)]
struct Rectangle {
    width: u32,
    height: u32,
}

impl Rectangle {
    fn new(width: u32, height: u32) -> Self {
        Self { width, height }
    }

    fn square(side: u32) -> Self {
        Self::new(side, side)
    }

    fn area(&self) -> u32 {
        self.width * self.height
    }

    fn perimeter(&self) -> u32 {
        self.width + self.height
    }

    fn fits_inside(&self, other: &Rectangle) -> bool {
        (self.width < other.width && self.height < other.height)
            || (self.height < other.width && self.width < other.height)
    }
}

fn main() {}
