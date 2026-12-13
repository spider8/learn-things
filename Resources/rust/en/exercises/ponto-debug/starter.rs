// Make it compile: the point has to be printable with {:?} and comparable with ==.

struct Point {
    x: i32,
    y: i32,
}

fn midpoint(a: &Point, b: &Point) -> Point {
    Point { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }
}

fn main() {
    let a = Point { x: 0, y: 0 };
    let b = Point { x: 10, y: 4 };
    let m = midpoint(&a, &b);
    println!("{m:?}");
    println!("{}", m == Point { x: 5, y: 2 });
}
