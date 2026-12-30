use super::*;

/// Counts each word
#[test]
fn counts_each() {
    let c = count_words("the cat saw the cat");
    assert_eq!(c.get("cat"), Some(&2));
    assert_eq!(c.get("saw"), Some(&1));
    assert_eq!(c.len(), 3);
}

/// Uppercase and lowercase count as the same word
#[test]
fn ignores_case() {
    let c = count_words("The cat and the Cat");
    assert_eq!(c.get("the"), Some(&2));
    assert_eq!(c.get("cat"), Some(&2));
    assert_eq!(c.get("The"), None);
}

/// Empty text has no words
#[test]
fn empty() {
    assert!(count_words("   ").is_empty());
}

/// times gives zero for what never appeared
#[test]
fn times_missing() {
    let c = count_words("one two");
    assert_eq!(times(&c, "three"), 0);
}

/// times ignores case too
#[test]
fn times_uppercase() {
    let c = count_words("Rome rome ROME");
    assert_eq!(times(&c, "Rome"), 3);
}

/// An accented capital counts as the same letter
#[test]
fn accented_capitals() {
    let c = count_words("Éclair éclair");
    assert_eq!(c.get("éclair"), Some(&2));
    assert_eq!(times(&c, "ÉCLAIR"), 2);
}
