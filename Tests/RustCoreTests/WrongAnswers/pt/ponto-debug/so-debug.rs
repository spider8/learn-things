// Só o Debug: o == continua sem compilar.
#[derive(Debug)]
struct Point {
    x: i32,
    y: i32,
}

fn midpoint(a: &Point, b: &Point) -> Point {
    Point { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }
}

fn main() {}
