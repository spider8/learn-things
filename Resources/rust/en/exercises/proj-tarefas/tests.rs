use super::*;

/// IDs are not reused after removal
#[test]
fn case_1() {
    let mut q = TaskBoard::new();
    assert_eq!(q.add("   "), None);
    let a = q.add("Read ch 1").unwrap();
    let b = q.add("Write tests").unwrap();
    assert_eq!((a, b), (1, 2));
    assert!(q.remove(2));
    assert!(!q.remove(99));
    let c = q.add("Review").unwrap();
    assert_eq!(c, 3);
}

/// Complete and filter pending tasks
#[test]
fn case_2() {
    let mut q = TaskBoard::new();
    let a = q.add("A").unwrap();
    let b = q.add("B").unwrap();
    assert!(q.complete(a));
    assert!(q.complete(a), "the ID still exists");
    assert!(!q.complete(42));
    let p = q.pending();
    assert_eq!(p.len(), 1);
    assert_eq!(p[0].id, b);
}

/// Export and import preserve state and next ID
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

/// Import reports real 1-based invalid line
#[test]
fn case_4() {
    assert_eq!(TaskBoard::import("1| |ok\n\n2|?|bad"), Err(3));
    assert_eq!(TaskBoard::import("1| |a\n1|x|b"), Err(2));
    assert_eq!(TaskBoard::import("1| |a\n2| |b\n1|x|c"), Err(3), "ID 1 is already on line 1");
    assert_eq!(TaskBoard::import("1| |a\n1| |b\nhello"), Err(2), "the first invalid one is line 2");
    assert_eq!(TaskBoard::import("hello\n1| |a\n1| |b"), Err(1), "the first invalid one is line 1");
}

/// Line breaks in a title become spaces, and the task comes back unchanged from export
#[test]
fn case_5() {
    let cases = [
        ("A\nB", "A B"),
        ("line 1\r\nline 2", "line 1  line 2"),
        ("A\rB", "A B"),
        ("\nend\n", "end"),
        ("a|b\tc", "a b\tc"),
        ("café", "café"),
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

/// The largest u32 never becomes an ID: there would be no next one
#[test]
fn case_6() {
    assert_eq!(TaskBoard::import("1| |a\n4294967295| |b"), Err(2));
    let mut b = TaskBoard::import("4294967293| |a").unwrap();
    assert_eq!(b.add("b"), Some(4294967294));
    assert_eq!(b.add("c"), None);
    assert_eq!(TaskBoard::import(&b.export()), Ok(b));
}

/// An empty board comes back empty, and the first ID is still 1
#[test]
fn case_8() {
    let mut b = TaskBoard::import(&TaskBoard::new().export()).unwrap();
    assert_eq!(b.add("a"), Some(1));
}

/// Malformed lines are refused, and the next ID follows the largest one
#[test]
fn case_7() {
    for bad in ["hello", "1|x", "a| |t", "0| |t", "1| |  "] {
        assert_eq!(TaskBoard::import(bad), Err(1), "bad = {bad}");
    }
    let mut b = TaskBoard::import("5| |a\n2|x|b").unwrap();
    assert_eq!(b.add("c"), Some(6));
}
