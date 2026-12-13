fn main() {
    let v = vec![1, 2, 3];
    let doubled = v.iter().map(|x| {
        println!("doubling {x}");
        x * 2
    });
    println!("before the sum");
    let total: i32 = doubled.sum();
    println!("{total}");
}
