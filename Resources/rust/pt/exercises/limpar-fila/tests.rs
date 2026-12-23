use super::*;

/// Preserva a ordem e os espaços do texto
#[test]
fn caso_1() {
    let mut v = vec![" A ".into(), "\t".into(), "".into(), "B".into()];
    limpar(&mut v);
    assert_eq!(v, [" A ", "B"]);
}

/// Só espaços
#[test]
fn caso_2() {
    let mut v = vec!["  ".into()];
    limpar(&mut v);
    assert!(v.is_empty());
}

/// Nenhum outro vetor é criado
#[test]
fn sem_alocar() {
    let mut v: Vec<String> = vec![" A ".into(), "".into(), "B".into()];
    let antes = ALOCACOES.get();
    limpar(&mut v);
    assert_eq!(ALOCACOES.get() - antes, 0, "alocações durante `limpar`");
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
