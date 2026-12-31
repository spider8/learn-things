use super::*;

/// Preserva a ordem e os espaços do texto
#[test]
fn case_1() {
    let mut v = vec![" A ".into(), "\t".into(), "".into(), "B".into()];
    clean(&mut v);
    assert_eq!(v, [" A ", "B"]);
}

/// Só espaços
#[test]
fn case_2() {
    let mut v = vec!["  ".into()];
    clean(&mut v);
    assert!(v.is_empty());
}

/// Nenhum outro vetor é criado
#[test]
fn no_allocation() {
    let mut v: Vec<String> = vec![" A ".into(), "".into(), "B".into()];
    let before = ALLOCATIONS.get();
    clean(&mut v);
    assert_eq!(ALLOCATIONS.get() - before, 0, "alocações durante `clean`");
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
