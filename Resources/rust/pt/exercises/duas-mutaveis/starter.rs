fn main() {
    let mut n = 1;
    // SAFETY: as duas são usadas uma de cada vez.
    unsafe {
        let a = &mut n;
        let b = &mut n;
        *a += 1;
        *b += 1;
    }
    println!("{n}");
}
