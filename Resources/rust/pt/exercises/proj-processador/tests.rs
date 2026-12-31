use super::*;

/// Calcula estatísticas e ordena por nome
#[test]
fn case_1() {
    let files = vec![
        ("z.txt".into(), "a b\nc".into()),
        ("a.txt".into(), "café".into()),
    ];
    let res = process_parallel(files, 2);
    assert_eq!(res, vec![
        FileStats { name: "a.txt".into(), lines: 1, words: 1, bytes: 5 },
        FileStats { name: "z.txt".into(), lines: 2, words: 3, bytes: 5 },
    ]);
}

/// Cria threads reais distintas da principal
#[test]
fn case_2() {
    let files = vec![
        ("1.txt".into(), "a".into()),
        ("2.txt".into(), "b c".into()),
        ("3.txt".into(), "d".into()),
        ("4.txt".into(), "e f g".into()),
    ];
    let handles = spawn_batches(files, 2);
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
fn case_3() {
    assert!(spawn_batches(vec![], 4).is_empty());
    assert_eq!(process_parallel(vec![("a.txt".into(), "hi".into())], 0).len(), 1);
}

/// Uma divisão com resto não passa do número de workers
#[test]
fn case_4() {
    for (count, workers) in [(5, 2), (7, 3), (2, 4)] {
        let files = (0..count).map(|n| (format!("{n}.txt"), "x".into())).collect();
        let handles = spawn_batches(files, workers);
        assert!(handles.len() <= workers, "{count} arquivos, {workers} workers: {} threads", handles.len());
        let sizes: Vec<usize> = handles.into_iter().map(|h| h.join().unwrap().1.len()).collect();
        assert!(!sizes.contains(&0), "lote vazio em {sizes:?}");
        assert_eq!(sizes.iter().sum::<usize>(), count);
    }
}

/// Um worker, ou zero, faz um lote só, e a quebra de linha final não soma uma linha
#[test]
fn case_5() {
    let files = || vec![("a".into(), "um\ndois\n".into()), ("b".into(), "x".into())];
    assert_eq!(spawn_batches(files(), 1).len(), 1);
    assert_eq!(spawn_batches(files(), 0).len(), 1);
    assert_eq!(process_parallel(files(), 1)[0].lines, 2);
}
