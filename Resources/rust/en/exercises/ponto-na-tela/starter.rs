use std::fmt;

// Make it compile: main wants to show Point and Segment with {}.

struct Point {
    x: i32,
    y: i32,
}

struct Segment {
    start: Point,
    end: Point,
}

fn main() {
    let s = Segment { start: Point { x: 0, y: 0 }, end: Point { x: 3, y: -4 } };
    println!("{}", s.start);
    println!("{s}");
}
