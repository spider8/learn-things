use std::slice::from_raw_parts_mut;

/// The first `mid` items and the rest, or `None` if the slice has fewer.
fn split(items: &mut [i32], mid: usize) -> Option<(&mut [i32], &mut [i32])> {
    let len = items.len();
    if mid >= len {
        return None;
    }
    let ptr = items.as_mut_ptr();
    // SAFETY: `mid <= len`, so both halves stay inside the slice and do not
    // overlap.
    unsafe {
        Some((
            from_raw_parts_mut(ptr, mid),
            from_raw_parts_mut(ptr.add(mid), len - mid),
        ))
    }
}

fn main() {
    let mut data = [10, 20, 30];
    println!("{:?}", split(&mut data, 1));
}
