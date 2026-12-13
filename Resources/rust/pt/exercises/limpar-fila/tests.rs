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
