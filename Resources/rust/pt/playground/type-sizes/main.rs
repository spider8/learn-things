use std::mem::{align_of, size_of};
use std::num::NonZeroU32;

fn mostrar<T>(nome: &str) {
    println!("{nome:<22} tamanho = {:>2} B | alinhamento = {:>2} B", size_of::<T>(), align_of::<T>());
}

fn main() {
    mostrar::<bool>("bool");
    mostrar::<char>("char");
    mostrar::<u32>("u32");
    mostrar::<Option<u32>>("Option<u32>");
    mostrar::<NonZeroU32>("NonZeroU32");
    mostrar::<Option<NonZeroU32>>("Option<NonZeroU32>");
    mostrar::<&u32>("&u32");
    mostrar::<Option<&u32>>("Option<&u32>");
    mostrar::<Box<u32>>("Box<u32>");
    mostrar::<Option<Box<u32>>>("Option<Box<u32>>");
    mostrar::<&str>("&str");
    mostrar::<String>("String");
    mostrar::<Vec<u8>>("Vec<u8>");
}
