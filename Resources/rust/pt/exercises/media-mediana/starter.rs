// Implemente as duas medidas. Uma lista vazia não tem média nem mediana.

fn media(valores: &[f64]) -> Option<f64> {
    None
}

fn mediana(valores: &[i32]) -> Option<f64> {
    None
}

fn main() {
    println!("{:?}", media(&[7.0, 8.5, 9.0]));
    println!("{:?}", mediana(&[5, 1, 4, 2]));
}
