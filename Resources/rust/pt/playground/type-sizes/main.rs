use std::mem::{align_of, size_of};
use std::num::NonZeroU32;

fn show<T>(name: &str) {
    println!("{name:<22} tamanho = {:>2} B | alinhamento = {:>2} B", size_of::<T>(), align_of::<T>());
}

fn main() {
    show::<bool>("bool");
    show::<char>("char");
    show::<u32>("u32");
    show::<Option<u32>>("Option<u32>");
    show::<NonZeroU32>("NonZeroU32");
    show::<Option<NonZeroU32>>("Option<NonZeroU32>");
    show::<&u32>("&u32");
    show::<Option<&u32>>("Option<&u32>");
    show::<Box<u32>>("Box<u32>");
    show::<Option<Box<u32>>>("Option<Box<u32>>");
    show::<&str>("&str");
    show::<String>("String");
    show::<Vec<u8>>("Vec<u8>");
}
