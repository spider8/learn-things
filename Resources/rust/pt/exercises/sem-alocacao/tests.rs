use super::*;

/// Acento ocupa dois bytes
#[test]
fn case_1() {
    assert_eq!(width("café:9:2"), 5);
}

/// Sem separador
#[test]
fn case_2() {
    assert_eq!(width("abc"), 3);
}

/// Começa pelo separador
#[test]
fn case_3() {
    assert_eq!(width(":abc"), 0);
}

/// Nada é copiado para o heap
#[test]
fn no_allocation() {
    let before = ALLOCATIONS.get();
    width("café:9:2");
    assert_eq!(ALLOCATIONS.get() - before, 0, "alocações durante `width`");
}

// Conta as alocações de cada thread, para um teste não ver as do outro.
struct Counter;

thread_local! {
    static ALLOCATIONS: std::cell::Cell<usize> = const { std::cell::Cell::new(0) };
}

unsafe impl std::alloc::GlobalAlloc for Counter {
    unsafe fn alloc(&self, layout: std::alloc::Layout) -> *mut u8 {
        ALLOCATIONS.set(ALLOCATIONS.get() + 1);
        unsafe { std::alloc::System.alloc(layout) }
    }
    unsafe fn dealloc(&self, ptr: *mut u8, layout: std::alloc::Layout) {
        unsafe { std::alloc::System.dealloc(ptr, layout) }
    }
}

#[global_allocator]
static ALLOCATOR: Counter = Counter;
