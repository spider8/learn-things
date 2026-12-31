# Streak and history

A **History** page shows, day by day, what was studied in the six courses: the exercises solved,
the questions and predictions answered, the chapters read and the reviews done. At the top are the
**streak** (how many days in a row with some study), the longest streak and a calendar of the last
months. All Courses gets a line with the streak and what has been done today.

The review log (`study-log.json`) already knows when each item was solved (`firstSolved`) and
reviewed (`lastReviewed`), but keeps only the last state of each item: it doesn't say what happened
on each day, or which chapters were read.

## What counts as study

A day counts toward the streak when it has at least one of these:

| Activity | Where it comes from |
|---|---|
| Solving an exercise or checkpoint (tests passing) | `StudyEvent.solved`, which the courses already send |
| Answering a question or prediction, right or wrong | `StudyEvent.solved` and `.missed` |
| Answering or redoing an item in the day's review | `StudyLog.review` |
| Reading a chapter or reading for the first time | new: the course counts it when it marks the chapter as read |

Reading a chapter counts because half of studying is reading: someone who spends the day reading a
long SQL chapter can't lose the streak. Every course marks a chapter as read when you reach its end
having seen at least half of the text (`ReadingSpot`), or through the ✓, and reports that to the log
right away, once per chapter. Just opening, or jumping to the end from the table of contents,
doesn't mark it. Unmarking doesn't erase the day.

These don't count: opening a hint, opening the solution, just opening a screen, running code in the
Playground.

## The streak

- **Current streak:** days in a row with study, ending today or yesterday. Today without study
  doesn't break the streak yet: the All Courses line says "study today to keep it".
- **Longest streak** and **days studied** in total, since history exists.
- **The day is the local calendar day** (`StudyDay`), as in review.
- No streak "freezing", no daily goals and no notifications (see Decisions).

## History on disk

A new file, `Application Support/LearnThings/history.json`, next to `study-log.json`, a single one
for both languages (the ids are the same). Each day keeps sets of keys, without repetition:

```swift
struct StudyDayRecord: Codable {
    var solved: Set<String>     // "rust/variaveis1": exercises, checkpoints, questions answered right
    var missed: Set<String>     // questions and predictions answered wrong
    var reviewed: Set<String>   // reviewed that day
    var reviewMissed: Set<String>   // the reviewed ones whose last answer of the day was wrong
    var read: Set<String>       // "sql/chapter:c20", "tcp/reading:camadas"
}
// history.json: { "days": { "2026-12-14": StudyDayRecord, ... } }
```

A year of daily study gives a few hundred KB. A separate file because the log is read and written
on every event, and history only grows.

**Start of history.** On the first launch with this version, history is filled with what the log
already has a date for: `firstSolved` (items solved after the log existed) and `lastReviewed`.
Progress from before the log has no dates, so it doesn't go in.

**Resetting a course's progress** doesn't erase history: it records what was done, not the state of
the course.

## Titles

History keeps only keys; titles come from the current language when shown:

- **Items** (exercises, questions, checkpoints): from the catalogs the app already reads
  (`catalogs`).
- **Chapters and readings:** a new catalog, `CourseEntry.places(language) -> [Place]`, with the
  route, the title and where it sits (the part of the course) of each screen that can be opened:
  chapters, readings, exercises, checkpoints. Runs off the main thread, like `items`. The notes and
  bookmarks feature uses the same catalog.

A key the course no longer knows (a chapter whose id changed) appears as the raw id, in gray, and
opens nothing.

## The History page

An app page in the sidebar, below Weak Spots: **History** (⌃⌘H, `-route history`), always visible.
The count next to it is the current streak.

```
┌────────────────────────────────────────────────────────────────┐
│  5 days in a row      longest: 12      31 days studied          │
│                                                                │
│  ▢▢▢▣▢▣▣  ... one column per week, Mon to Sun, up to a year ... │
│  ▢▣▣▣▢▢▣                                                       │
│                                                                │
│  Today                                                         │
│   [Rs] Solved    Borrow instead of copying · References        │
│   [SQL] Read     20. Locks                                     │
│   Reviewed 8 items, 6 right                                    │
│  Yesterday                                                     │
│   ...                                                          │
└────────────────────────────────────────────────────────────────┘
```

- **Calendar:** as many weeks as fit in the width (from 13 to 53; in the default window, a year),
  one square per day, stronger the more activities.
  Clicking a day scrolls the list to it. Each square has an accessibility label ("December 14: 3
  exercises, 1 chapter").
- **List:** the days with study, newest to oldest, each with the activities grouped by type, with
  the course badge, the title and the place. Clicking opens the item or chapter in the course
  (`reveal(item:)` or `open(route:anchor:)`). Review shows up in a single line per day ("Reviewed 8
  items, 6 right"), which opens the review if there is still something to review.
- Days without study don't appear in the list; a gap of more than one day appears as a discreet
  line ("3 days without study").
- No history yet: an empty state that says what counts as study.

## In All Courses

Below the title, before the review section, a single line:

- with a streak and study today: the `flame` symbol and "5 days in a row · today: 2 exercises,
  1 chapter";
- with a streak and nothing today: "5 days in a row · study today to keep it";
- without a streak: nothing.

The whole line opens History.

## Where the code lives

- `LearnCore/StudyHistory.swift`: `StudyDayRecord`, `StudyHistory` (the file, `record`, the initial
  fill) and the pure calculations (`streak(today:)`, `longest`, `days`), with tests.
- `StudyLog` passes on to history what it receives (`record`, `review`); the `StudyRecorder`
  protocol gains `recordRead(route:course:)`, and `CourseStudy` gains `read(_ route:)`.
- Each course calls `study.read(route)` whenever you reach the end of a chapter or mark the ✓.
  History is who decides that only the first reading counts: it ignores a route already read on
  some day. So no course needs to keep new state.
- `CourseEntry.places` in each course, with a test (`CoursePlacesTests`) that every route in the
  catalog opens (`Route(key:)`) in both languages.
- `LearnThings/HistoryView.swift`: the page and the calendar; the All Courses line in
  `LibraryView`.

## Phases

1. **History on disk:** `StudyHistory`, the `StudyLog` pass-through, the initial fill, the streak
   calculations. Tests of the calculations (day rollover, gap, today without study, time zone) and
   of the file.
2. **Chapters read and places catalog:** `read` in the four courses and `places` in the six, with
   tests that the routes open and that reading twice counts once.
3. **Page and All Courses line.** In the VM: dark and light, English and Portuguese, default and
   minimum; empty history, one day, several days with a gap; open an item and a chapter from the
   list.
4. **Wrap-up:** README in both languages with a screenshot, `gotchas.md`, `PLAN.md`.

## Out of scope

- Daily goals, reminders and notifications.
- Study time (timing open screens).
- Charts per course or exporting history.
- Rebuilding days from before the log out of old progress, which has no dates.

## Decisions

Approved as recommended, on December 14, 2026.

1. **Does reading a chapter count as study?** I recommend yes, once per chapter, on the first
   reading. Without that, a whole day of reading doesn't count.
2. **"Freeze" the streak on a day without study?** I recommend no. The streak is for you to see the
   rhythm, not to punish; a missed day zeroes the current one, but the longest streak and the
   calendar still show what was done.
3. **Its own file (`history.json`) or inside `study-log.json`?** I recommend its own file: the log
   is rewritten on every event and history only grows.
4. **Does resetting a course erase its history?** I recommend no: history records what happened.
5. **Order of the two features.** I recommend doing this one first: it creates the places catalog
   (`places`) that notes and bookmarks also use.
