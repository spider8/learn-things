use super::*;

/// A new scoreboard starts at 0-0
#[test]
fn starts_at_zero() {
    assert_eq!(game::Scoreboard::new().text(), "0-0");
}

/// Each goal counts for its own side
#[test]
fn goals() {
    let mut s = game::Scoreboard::new();
    s.home_goal();
    s.home_goal();
    s.away_goal();
    assert_eq!(s.text(), "2-1");
}
