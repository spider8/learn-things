use super::*;

/// Both halves are recorded, in order
#[test]
fn both_halves() {
    assert_eq!(game(), "0-0 | 1-0 | 1-1");
}

/// record appends an event
#[test]
fn records_event() {
    let mut score = String::from("kickoff");
    record(&mut score, "goal");
    assert_eq!(score, "kickoff | goal");
}
