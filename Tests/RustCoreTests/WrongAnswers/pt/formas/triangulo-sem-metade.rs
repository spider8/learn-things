use std::f64::consts::PI;

enum Shape {
    Circle { radius: f64 },
    Rectangle { width: f64, height: f64 },
    Triangle { base: f64, height: f64 },
}

impl Shape {
    fn area(&self) -> f64 {
        match self {
            Shape::Circle { radius } => 2.0 * PI * radius,
            Shape::Rectangle { width, height } => width * height,
            Shape::Triangle { base, height } => base * height,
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

fn main() {}
