use std::slice::from_raw_parts_mut;

/// Os `meio` primeiros itens e o resto, ou `None` se a slice não tem tantos.
fn dividir(itens: &mut [i32], meio: usize) -> Option<(&mut [i32], &mut [i32])> {
    let len = itens.len();
    if meio >= len {
        return None;
    }
    let ptr = itens.as_mut_ptr();
    // SAFETY: `meio <= len`, então as duas metades ficam dentro da slice e não se
    // sobrepõem.
    unsafe {
        Some((
            from_raw_parts_mut(ptr, meio),
            from_raw_parts_mut(ptr.add(meio), len - meio),
        ))
    }
}

fn main() {
    let mut dados = [10, 20, 30];
    println!("{:?}", dividir(&mut dados, 1));
}
