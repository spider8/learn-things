use super::*;

/// IDs não são reutilizados após remoção
#[test]
fn case_1() {
    let mut q = TaskBoard::new();
    assert_eq!(q.add("   "), None);
    let a = q.add("Ler cap 1").unwrap();
    let b = q.add("Fazer testes").unwrap();
    assert_eq!((a, b), (1, 2));
    assert!(q.remove(2));
    assert!(!q.remove(99));
    let c = q.add("Revisar").unwrap();
    assert_eq!(c, 3);
}

/// Concluir e filtrar pendentes
#[test]
fn case_2() {
    let mut q = TaskBoard::new();
    let a = q.add("A").unwrap();
    let b = q.add("B").unwrap();
    assert!(q.complete(a));
    assert!(q.complete(a), "o ID continua existindo");
    assert!(!q.complete(42));
    let p = q.pending();
    assert_eq!(p.len(), 1);
    assert_eq!(p[0].id, b);
}

/// Exportação e importação preservam estado e próximo ID
#[test]
fn case_3() {
    let mut q = TaskBoard::new();
    let a = q.add("A|B").unwrap();
    q.add("C").unwrap();
    q.complete(a);
    let dumped = q.export();
    assert_eq!(dumped.lines().collect::<Vec<_>>(), ["1|x|A B", "2| |C"]);
    let mut loaded = TaskBoard::import(&dumped).unwrap();
    assert_eq!(loaded, q);
    assert_eq!(loaded.add("D"), Some(3));
}

/// Importação relata o número real da linha inválida
#[test]
fn case_4() {
    assert_eq!(TaskBoard::import("1| |ok\n\n2|?|ruim"), Err(3));
    assert_eq!(TaskBoard::import("1| |a\n1|x|b"), Err(2));
    assert_eq!(TaskBoard::import("1| |a\n2| |b\n1|x|c"), Err(3), "o ID 1 já está na linha 1");
    assert_eq!(TaskBoard::import("1| |a\n1| |b\noi"), Err(2), "a primeira inválida é a linha 2");
    assert_eq!(TaskBoard::import("oi\n1| |a\n1| |b"), Err(1), "a primeira inválida é a linha 1");
}

/// Quebras de linha no título viram espaço, e a tarefa volta igual da exportação
#[test]
fn case_5() {
    let cases = [
        ("A\nB", "A B"),
        ("linha 1\r\nlinha 2", "linha 1  linha 2"),
        ("A\rB", "A B"),
        ("\nfim\n", "fim"),
        ("a|b\tc", "a b\tc"),
        ("ação", "ação"),
    ];
    let mut q = TaskBoard::new();
    for (title, expected) in cases {
        let id = q.add(title).unwrap();
        let task = q.items.iter().find(|t| t.id == id).unwrap();
        assert_eq!(task.title, expected);
    }
    assert_eq!(q.add("\n\r\n"), None);
    q.complete(2);
    q.remove(4);
    let loaded = TaskBoard::import(&q.export());
    assert_eq!(loaded, Ok(q));
}

/// O maior u32 não vira ID: não sobraria um próximo
#[test]
fn case_6() {
    assert_eq!(TaskBoard::import("1| |a\n4294967295| |b"), Err(2));
    let mut b = TaskBoard::import("4294967293| |a").unwrap();
    assert_eq!(b.add("b"), Some(4294967294));
    assert_eq!(b.add("c"), None);
    assert_eq!(TaskBoard::import(&b.export()), Ok(b));
}

/// Um quadro vazio volta vazio, e o primeiro ID continua sendo 1
#[test]
fn case_8() {
    let mut b = TaskBoard::import(&TaskBoard::new().export()).unwrap();
    assert_eq!(b.add("a"), Some(1));
}

/// Linhas malformadas são recusadas, e o próximo ID segue o maior
#[test]
fn case_7() {
    for bad in ["oi", "1|x", "a| |t", "0| |t", "1| |  "] {
        assert_eq!(TaskBoard::import(bad), Err(1), "ruim = {bad}");
    }
    let mut b = TaskBoard::import("5| |a\n2|x|b").unwrap();
    assert_eq!(b.add("c"), Some(6));
}
