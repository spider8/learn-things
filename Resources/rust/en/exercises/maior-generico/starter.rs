// Implement both functions for any type that can be compared.

fn largest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    None
}

fn smallest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    None
}

fn main() {
    println!("{:?} {:?}", largest(&[3, 9, 2]), smallest(&[3, 9, 2]));
    println!("{:?} {:?}", largest(&["pear", "grape"]), smallest::<f64>(&[]));
}
