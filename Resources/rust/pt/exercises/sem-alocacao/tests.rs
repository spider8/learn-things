use super::*;

/// Acento ocupa dois bytes
#[test]
fn caso_1() {
    assert_eq!(largura("café:9:2"), 5);
}

/// Sem separador
#[test]
fn caso_2() {
    assert_eq!(largura("abc"), 3);
}

/// Começa pelo separador
#[test]
fn caso_3() {
    assert_eq!(largura(":abc"), 0);
}

/// Nada é copiado para o heap
#[test]
fn sem_alocar() {
    let antes = ALOCACOES.get();
    largura("café:9:2");
    assert_eq!(ALOCACOES.get() - antes, 0, "alocações durante `largura`");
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
