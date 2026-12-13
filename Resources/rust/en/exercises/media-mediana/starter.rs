// Implement both measures. An empty list has no mean and no median.

fn mean(values: &[f64]) -> Option<f64> {
    None
}

fn median(values: &[i32]) -> Option<f64> {
    None
}

fn main() {
    println!("{:?}", mean(&[7.0, 8.5, 9.0]));
    println!("{:?}", median(&[5, 1, 4, 2]));
}
