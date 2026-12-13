// Implement the methods of Rectangle.

#[derive(Debug, PartialEq)]
struct Rectangle {
    width: u32,
    height: u32,
}

impl Rectangle {
    fn new(width: u32, height: u32) -> Self {
        Self { width: 0, height: 0 }
    }

    fn square(side: u32) -> Self {
        Self::new(0, 0)
    }

    fn area(&self) -> u32 {
        0
    }

    fn perimeter(&self) -> u32 {
        0
    }

    fn fits_inside(&self, other: &Rectangle) -> bool {
        false
    }
}

fn main() {
    let photo = Rectangle::new(10, 15);
    let frame = Rectangle::new(12, 18);
    println!("{photo:?}: area {}, fits: {}", photo.area(), photo.fits_inside(&frame));
}
