// Implement area and name for the three shapes.

use std::f64::consts::PI;

enum Shape {
    Circle { radius: f64 },
    Rectangle { width: f64, height: f64 },
    Triangle { base: f64, height: f64 },
}

impl Shape {
    fn area(&self) -> f64 {
        0.0
    }

    fn name(&self) -> &str {
        ""
    }
}

fn main() {
    let shapes = [
        Shape::Circle { radius: 1.0 },
        Shape::Rectangle { width: 3.0, height: 2.0 },
        Shape::Triangle { base: 4.0, height: 5.0 },
    ];
    for s in &shapes {
        println!("{}: {:.2}", s.name(), s.area());
    }
}
