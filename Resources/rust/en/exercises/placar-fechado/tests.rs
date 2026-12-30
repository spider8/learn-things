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

/// The fields stay closed to code outside the module
#[test]
fn private_fields() {
    fn closed(field: &dyn std::any::Any) -> bool {
        field.is::<()>()
    }
    let p = game::Scoreboard::new();
    assert!(closed(&p.home), "the field `home` is public");
    assert!(closed(&p.away), "the field `away` is public");
}

// Outside the module, Rust skips a private field and looks for the same name in the Deref target.
// If the scoreboard's field is public, that is the one that shows up here.
pub struct Decoy {
    home: (),
    away: (),
}
impl std::ops::Deref for game::Scoreboard {
    type Target = Decoy;
    fn deref(&self) -> &Self::Target {
        &Decoy { home: (), away: () }
    }
}

/// A second away goal adds to the first
#[test]
fn two_away_goals() {
    let mut s = game::Scoreboard::new();
    s.away_goal();
    s.away_goal();
    assert_eq!(s.text(), "0-2");
}
