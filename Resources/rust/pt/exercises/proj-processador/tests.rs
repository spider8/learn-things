use super::*;

/// Calcula estatísticas e ordena por nome
#[test]
fn caso_1() {
    let files = vec![
        ("z.txt".into(), "a b\nc".into()),
        ("a.txt".into(), "café".into()),
    ];
    let res = processar_em_paralelo(files, 2);
    assert_eq!(res, vec![
        ResumoArquivo { nome: "a.txt".into(), linhas: 1, palavras: 1, bytes: 5 },
        ResumoArquivo { nome: "z.txt".into(), linhas: 2, palavras: 3, bytes: 5 },
    ]);
}

/// Cria threads reais distintas da principal
#[test]
fn caso_2() {
    let files = vec![
        ("1.txt".into(), "a".into()),
        ("2.txt".into(), "b c".into()),
        ("3.txt".into(), "d".into()),
        ("4.txt".into(), "e f g".into()),
    ];
    let handles = iniciar_lotes(files, 2);
    assert_eq!(handles.len(), 2);
    let main_id = thread::current().id();
    let mut total = 0;
    for h in handles {
        let expected = h.thread().id();
        assert_ne!(expected, main_id);
        let (actual, batch) = h.join().unwrap();
        assert_eq!(actual, expected);
        assert!(!batch.is_empty());
        total += batch.len();
    }
    assert_eq!(total, 4);
}

/// Lista vazia e workers == 0 não causam pânico
#[test]
fn caso_3() {
    assert!(iniciar_lotes(vec![], 4).is_empty());
    assert_eq!(processar_em_paralelo(vec![("a.txt".into(), "hi".into())], 0).len(), 1);
}

/// Uma divisão com resto não passa do número de workers
#[test]
fn caso_4() {
    for (quantos, workers) in [(5, 2), (7, 3), (2, 4)] {
        let files = (0..quantos).map(|n| (format!("{n}.txt"), "x".into())).collect();
        let handles = iniciar_lotes(files, workers);
        assert!(handles.len() <= workers, "{quantos} arquivos, {workers} workers: {} threads", handles.len());
        let tamanhos: Vec<usize> = handles.into_iter().map(|h| h.join().unwrap().1.len()).collect();
        assert!(!tamanhos.contains(&0), "lote vazio em {tamanhos:?}");
        assert_eq!(tamanhos.iter().sum::<usize>(), quantos);
    }
}

/// Um worker, ou zero, faz um lote só, e a quebra de linha final não soma uma linha
#[test]
fn caso_5() {
    let arquivos = || vec![("a".into(), "um\ndois\n".into()), ("b".into(), "x".into())];
    assert_eq!(iniciar_lotes(arquivos(), 1).len(), 1);
    assert_eq!(iniciar_lotes(arquivos(), 0).len(), 1);
    assert_eq!(processar_em_paralelo(arquivos(), 1)[0].linhas, 2);
}
