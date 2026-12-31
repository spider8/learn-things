use std::slice::from_raw_parts_mut;

/// Os `mid` primeiros itens e o resto, ou `None` se a slice não tem tantos.
fn split(items: &mut [i32], mid: usize) -> Option<(&mut [i32], &mut [i32])> {
    let len = items.len();
    if mid >= len {
        return None;
    }
    let ptr = items.as_mut_ptr();
    // SAFETY: `mid <= len`, então as duas metades ficam dentro da slice e não se
    // sobrepõem.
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
