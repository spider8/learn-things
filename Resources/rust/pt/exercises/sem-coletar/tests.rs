use super::*;

/// Preserva a ordem
#[test]
fn case_1() {
    assert_eq!(first(&[1, -14, 7]), Some(-14));
    assert_eq!(first(&[21, 7, 35]), Some(21));
}

/// Zero
#[test]
fn case_2() {
    assert_eq!(first(&[0, 7]), Some(0));
}

/// Sem resultado
#[test]
fn case_3() {
    assert_eq!(first(&[1, 2]), None);
}

/// Nenhuma lista é montada
#[test]
fn no_allocation() {
    let before = ALLOCATIONS.get();
    first(&[1, -14, 7]);
    assert_eq!(ALLOCATIONS.get() - before, 0, "alocações durante `first`");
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
