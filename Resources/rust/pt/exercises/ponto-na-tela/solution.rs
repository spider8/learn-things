use std::fmt;

struct Point {
    x: i32,
    y: i32,
}

struct Segment {
    start: Point,
    end: Point,
}

impl fmt::Display for Point {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "({}, {})", self.x, self.y)
    }
}

impl fmt::Display for Segment {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{} até {}", self.start, self.end)
    }
}

fn main() {
    let s = Segment { start: Point { x: 0, y: 0 }, end: Point { x: 3, y: -4 } };
    println!("{}", s.start);
    println!("{s}");
}
