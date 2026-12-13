use super::*;

/// The point halfway between two points
#[test]
fn halfway_point() {
    let m = midpoint(&Point { x: 0, y: 0 }, &Point { x: 10, y: 4 });
    assert_eq!(m, Point { x: 5, y: 2 });
}

/// The debug format shows the fields
#[test]
fn debug_format() {
    assert_eq!(format!("{:?}", Point { x: 1, y: -2 }), "Point { x: 1, y: -2 }");
}
