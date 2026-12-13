fn safe_swap<T>(slice: &mut [T], i: usize, j: usize) -> bool {
    if i >= slice.len() || j >= slice.len() {
        return false;
    }
    if i == j {
        return true;
    }
    let ptr = slice.as_mut_ptr();
    // SAFETY: `i` and `j` are both less than `slice.len()` and distinct,
    // so both pointers are valid, aligned and non-overlapping.
    unsafe {
        std::ptr::swap(ptr.add(i), ptr.add(j));
    }
    true
}

fn main() {
    let mut v = [10, 20, 30];
    safe_swap(&mut v, 0, 2);
    println!("{v:?}");
}
