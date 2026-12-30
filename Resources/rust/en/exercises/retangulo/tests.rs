use super::*;

/// new stores the width and the height
#[test]
fn new() {
    let r = Rectangle::new(3, 4);
    assert_eq!(r.width, 3);
    assert_eq!(r.height, 4);
}

/// A square has equal sides
#[test]
fn square() {
    assert_eq!(Rectangle::square(5), Rectangle::new(5, 5));
}

/// Area and perimeter of a 3 by 4
#[test]
fn measurements() {
    let r = Rectangle::new(3, 4);
    assert_eq!(r.area(), 12);
    assert_eq!(r.perimeter(), 14);
}

/// A smaller one fits inside a bigger one, and not the other way around
#[test]
fn fits() {
    let photo = Rectangle::new(10, 15);
    let frame = Rectangle::new(12, 18);
    assert!(photo.fits_inside(&frame));
    assert!(!frame.fits_inside(&photo));
}

/// Turning the rectangle on its side is allowed
#[test]
fn sideways() {
    let door = Rectangle::new(200, 80);
    let truck = Rectangle::new(90, 250);
    assert!(door.fits_inside(&truck));
}

/// The same size also fits
#[test]
fn same_size() {
    let a = Rectangle::square(7);
    assert!(a.fits_inside(&Rectangle::square(7)));
}

/// The same size fits on a rectangle that is not a square, upright and sideways
#[test]
fn same_size_upright_and_sideways() {
    let a = Rectangle::new(3, 4);
    assert!(a.fits_inside(&Rectangle::new(3, 4)));
    assert!(a.fits_inside(&Rectangle::new(4, 3)));
}

/// One side that fits is not enough
#[test]
fn one_side_is_not_enough() {
    assert!(!Rectangle::new(20, 5).fits_inside(&Rectangle::new(10, 10)));
}
