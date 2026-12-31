// Implemente as duas funções para qualquer tipo comparável.

fn largest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    None
}

fn smallest<T: PartialOrd>(list: &[T]) -> Option<&T> {
    None
}

fn main() {
    println!("{:?} {:?}", largest(&[3, 9, 2]), smallest(&[3, 9, 2]));
    println!("{:?} {:?}", largest(&["pera", "uva"]), smallest::<f64>(&[]));
}
