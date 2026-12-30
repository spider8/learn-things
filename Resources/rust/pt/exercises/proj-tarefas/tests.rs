use super::*;

/// IDs não são reutilizados após remoção
#[test]
fn caso_1() {
    let mut q = QuadroTarefas::new();
    assert_eq!(q.adicionar("   "), None);
    let a = q.adicionar("Ler cap 1").unwrap();
    let b = q.adicionar("Fazer testes").unwrap();
    assert_eq!((a, b), (1, 2));
    assert!(q.remover(2));
    assert!(!q.remover(99));
    let c = q.adicionar("Revisar").unwrap();
    assert_eq!(c, 3);
}

/// Concluir e filtrar pendentes
#[test]
fn caso_2() {
    let mut q = QuadroTarefas::new();
    let a = q.adicionar("A").unwrap();
    let b = q.adicionar("B").unwrap();
    assert!(q.concluir(a));
    assert!(q.concluir(a), "o ID continua existindo");
    assert!(!q.concluir(42));
    let p = q.pendentes();
    assert_eq!(p.len(), 1);
    assert_eq!(p[0].id, b);
}

/// Exportação e importação preservam estado e próximo ID
#[test]
fn caso_3() {
    let mut q = QuadroTarefas::new();
    let a = q.adicionar("A|B").unwrap();
    q.adicionar("C").unwrap();
    q.concluir(a);
    let dumped = q.exportar();
    assert_eq!(dumped.lines().collect::<Vec<_>>(), ["1|x|A B", "2| |C"]);
    let mut loaded = QuadroTarefas::importar(&dumped).unwrap();
    assert_eq!(loaded, q);
    assert_eq!(loaded.adicionar("D"), Some(3));
}

/// Importação relata o número real da linha inválida
#[test]
fn caso_4() {
    assert_eq!(QuadroTarefas::importar("1| |ok\n\n2|?|ruim"), Err(3));
    assert_eq!(QuadroTarefas::importar("1| |a\n1|x|b"), Err(2));
    assert_eq!(QuadroTarefas::importar("1| |a\n2| |b\n1|x|c"), Err(3), "o ID 1 já está na linha 1");
    assert_eq!(QuadroTarefas::importar("1| |a\n1| |b\noi"), Err(2), "a primeira inválida é a linha 2");
    assert_eq!(QuadroTarefas::importar("oi\n1| |a\n1| |b"), Err(1), "a primeira inválida é a linha 1");
}

/// Quebras de linha no título viram espaço, e a tarefa volta igual da exportação
#[test]
fn caso_5() {
    let casos = [
        ("A\nB", "A B"),
        ("linha 1\r\nlinha 2", "linha 1  linha 2"),
        ("A\rB", "A B"),
        ("\nfim\n", "fim"),
        ("a|b\tc", "a b\tc"),
        ("ação", "ação"),
    ];
    let mut q = QuadroTarefas::new();
    for (titulo, esperado) in casos {
        let id = q.adicionar(titulo).unwrap();
        let tarefa = q.itens.iter().find(|t| t.id == id).unwrap();
        assert_eq!(tarefa.titulo, esperado);
    }
    assert_eq!(q.adicionar("\n\r\n"), None);
    q.concluir(2);
    q.remover(4);
    let lido = QuadroTarefas::importar(&q.exportar());
    assert_eq!(lido, Ok(q));
}

/// O maior u32 não vira ID: não sobraria um próximo
#[test]
fn caso_6() {
    assert_eq!(QuadroTarefas::importar("1| |a\n4294967295| |b"), Err(2));
    let mut q = QuadroTarefas::importar("4294967293| |a").unwrap();
    assert_eq!(q.adicionar("b"), Some(4294967294));
    assert_eq!(q.adicionar("c"), None);
    assert_eq!(QuadroTarefas::importar(&q.exportar()), Ok(q));
}

/// Um quadro vazio volta vazio, e o primeiro ID continua sendo 1
#[test]
fn caso_8() {
    let mut q = QuadroTarefas::importar(&QuadroTarefas::new().exportar()).unwrap();
    assert_eq!(q.adicionar("a"), Some(1));
}

/// Linhas malformadas são recusadas, e o próximo ID segue o maior
#[test]
fn caso_7() {
    for ruim in ["oi", "1|x", "a| |t", "0| |t", "1| |  "] {
        assert_eq!(QuadroTarefas::importar(ruim), Err(1), "ruim = {ruim}");
    }
    let mut q = QuadroTarefas::importar("5| |a\n2|x|b").unwrap();
    assert_eq!(q.adicionar("c"), Some(6));
}
