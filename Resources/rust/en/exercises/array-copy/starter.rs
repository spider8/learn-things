fn main() {
    let a = [1_u8; 4096];
    let mut b = a;
    b[0] = 9;
    println!("{} {}", a[0], b[0]);
}
