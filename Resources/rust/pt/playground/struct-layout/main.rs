use std::mem::size_of;

#[allow(dead_code)]
#[repr(C)]
struct EspalhadaC { a: u8, b: u64, c: u8 }

#[allow(dead_code)]
#[repr(C)]
struct AgrupadaC { b: u64, a: u8, c: u8 }

#[allow(dead_code)]
struct PadraoRust { a: u8, b: u64, c: u8 }

fn main() {
    println!("repr(C) espalhada (u8, u64, u8): {} bytes", size_of::<EspalhadaC>());
    println!("repr(C) agrupada  (u64, u8, u8): {} bytes", size_of::<AgrupadaC>());
    println!("Layout padrão do Rust          : {} bytes", size_of::<PadraoRust>());
    println!();
    println!("No layout padrão o compilador pode reordenar campos para reduzir padding.");
}
