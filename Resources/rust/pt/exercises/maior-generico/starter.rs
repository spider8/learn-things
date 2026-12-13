// Implemente as duas funções para qualquer tipo comparável.

fn maior<T: PartialOrd>(lista: &[T]) -> Option<&T> {
    None
}

fn menor<T: PartialOrd>(lista: &[T]) -> Option<&T> {
    None
}

fn main() {
    println!("{:?} {:?}", maior(&[3, 9, 2]), menor(&[3, 9, 2]));
    println!("{:?} {:?}", maior(&["pera", "uva"]), menor::<f64>(&[]));
}
