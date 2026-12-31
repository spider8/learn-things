use std::f64::consts::PI;

enum Shape {
    Circle { radius: f64 },
    Rectangle { width: f64, height: f64 },
    Triangle { base: f64, height: f64 },
}

impl Shape {
    fn area(&self) -> f64 {
        match self {
            Shape::Circle { radius } => PI * radius * radius,
            Shape::Rectangle { width, height } => width * height,
            Shape::Triangle { base, height } => base * height / 2.0,
        }
    }

    fn name(&self) -> &str {
        match self {
            Shape::Circle { .. } => "círculo",
            Shape::Rectangle { .. } => "retângulo",
            Shape::Triangle { .. } => "triângulo",
        }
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
