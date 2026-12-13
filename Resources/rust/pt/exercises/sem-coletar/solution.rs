fn primeiro(v: &[i32]) -> Option<i32> {
    v.iter().copied().find(|x| x % 7 == 0)
}

fn main() {
    println!("{:?}", primeiro(&[2, 14, 7]));
}
