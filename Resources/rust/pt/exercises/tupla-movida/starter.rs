fn main() {
    let point = (3, 4);
    let other = point;
    let record = (String::from("Ana"), 31);
    let copy = record;
    println!("{} {} {}", point.0, other.1, record.1);
    println!("{}", copy.0);
}
