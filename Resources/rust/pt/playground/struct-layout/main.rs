use std::mem::size_of;

#[allow(dead_code)]
#[repr(C)]
struct SpreadC { a: u8, b: u64, c: u8 }

#[allow(dead_code)]
#[repr(C)]
struct GroupedC { b: u64, a: u8, c: u8 }

#[allow(dead_code)]
struct DefaultRust { a: u8, b: u64, c: u8 }

fn main() {
    println!("repr(C) espalhada (u8, u64, u8): {} bytes", size_of::<SpreadC>());
    println!("repr(C) agrupada  (u64, u8, u8): {} bytes", size_of::<GroupedC>());
    println!("Layout padrão do Rust          : {} bytes", size_of::<DefaultRust>());
    println!();
    println!("No layout padrão o compilador pode reordenar campos para reduzir padding.");
}
