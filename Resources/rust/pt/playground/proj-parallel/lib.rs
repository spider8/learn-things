use std::fs;
use std::path::PathBuf;
use std::thread;

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct FileStats {
    pub name: String,
    pub lines: usize,
    pub words: usize,
    pub bytes: usize,
}

pub fn process_files(paths: Vec<PathBuf>, workers: usize) -> Vec<FileStats> {
    if paths.is_empty() { return Vec::new(); }
    let n = workers.max(1).min(paths.len());
    let size = paths.len().div_ceil(n);
    let mut iter = paths.into_iter();
    let mut handles = Vec::new();
    while handles.len() < n {
        let batch: Vec<PathBuf> = iter.by_ref().take(size).collect();
        if batch.is_empty() { break; }
        handles.push(thread::spawn(move || {
            batch.into_iter().filter_map(|p| {
                let text = fs::read_to_string(&p).ok()?;
                let name = p.file_name()?.to_string_lossy().into_owned();
                Some(FileStats {
                    name,
                    lines: text.lines().count(),
                    words: text.split_whitespace().count(),
                    bytes: text.len(),
                })
            }).collect::<Vec<_>>()
        }));
    }
    let mut all: Vec<_> = handles.into_iter().flat_map(|h| h.join().unwrap()).collect();
    all.sort_by(|a, b| a.name.cmp(&b.name));
    all
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn processes_and_sorts() {
        let dir = std::env::temp_dir().join(format!("learnrust-test-{}", std::process::id()));
        fs::create_dir_all(&dir).unwrap();
        let a = dir.join("z.txt");
        let b = dir.join("a.txt");
        fs::write(&a, "um dois\ntres").unwrap();
        fs::write(&b, "quatro").unwrap();
        let res = process_files(vec![a, b], 2);
        let _ = fs::remove_dir_all(&dir);
        assert_eq!(res.len(), 2);
        assert_eq!(res[0].name, "a.txt");
        assert_eq!(res[1].words, 3);
    }
}
