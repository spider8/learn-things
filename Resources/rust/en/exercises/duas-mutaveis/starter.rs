fn main() {
    let mut n = 1;
    // SAFETY: the two are used one at a time.
    unsafe {
        let a = &mut n;
        let b = &mut n;
        *a += 1;
        *b += 1;
    }
    println!("{n}");
}
