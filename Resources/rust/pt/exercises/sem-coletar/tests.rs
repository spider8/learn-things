use super::*;

/// Preserva a ordem
#[test]
fn caso_1() {
    assert_eq!(primeiro(&[1, -14, 7]), Some(-14));
    assert_eq!(primeiro(&[21, 7, 35]), Some(21));
}

/// Zero
#[test]
fn caso_2() {
    assert_eq!(primeiro(&[0, 7]), Some(0));
}

/// Sem resultado
#[test]
fn caso_3() {
    assert_eq!(primeiro(&[1, 2]), None);
}

/// Nenhuma lista é montada
#[test]
fn sem_alocar() {
    let antes = ALOCACOES.get();
    primeiro(&[1, -14, 7]);
    assert_eq!(ALOCACOES.get() - antes, 0, "alocações durante `primeiro`");
}

// Conta as alocações de cada thread, para um teste não ver as do outro.
struct Contador;

thread_local! {
    static ALOCACOES: std::cell::Cell<usize> = const { std::cell::Cell::new(0) };
}

unsafe impl std::alloc::GlobalAlloc for Contador {
    unsafe fn alloc(&self, layout: std::alloc::Layout) -> *mut u8 {
        ALOCACOES.set(ALOCACOES.get() + 1);
        unsafe { std::alloc::System.alloc(layout) }
    }
    unsafe fn dealloc(&self, ptr: *mut u8, layout: std::alloc::Layout) {
        unsafe { std::alloc::System.dealloc(ptr, layout) }
    }
}

#[global_allocator]
static ALOCADOR: Contador = Contador;
