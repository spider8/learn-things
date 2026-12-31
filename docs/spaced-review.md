# Spaced review and weak spots

Proposal of December 14, 2026. The decisions marked **(to decide)** are gathered at the end, each with
a recommendation.

The goal is to bring back, at growing intervals, what the student has already solved in any of the six
courses, starting with what they solved with help or got wrong. Today, whoever finishes a chapter
never sees that content again.

## What the code has today

Checked in the code and in the `Resources` of this date:

- **Progress has no dates.** The `ExerciseProgress` (`CodeUI`, `SQLUI`, `ParsersCore`) and
  `CheckpointProgress` (`TCPUI`) store `solved`, `passed`, `total`, `hintsShown` and `sawSolution`.
  They do not record when anything happened.
- **Progress is one file per language** (`progresso.json` and `progress-en.json`), because the
  student's code is written on top of the starter file of each language. What is solved, the hints and
  the chapters read count in both (`SharedProgress`). SQL is the exception: a single
  `progresso.json`, for both. **The ids are the same in both languages** (checked in the SQL guide and
  exercises, the Parsers exercises, the TCP checkpoints and the folders of the Rust, Go and Shell
  exercises).
- **`sawSolution` does not mean the same thing in every course.** In the SQL guide exercises
  (`GuideExerciseCard.openSolution`), it is only set when the solution is opened before solving. In
  `CodeUI`, TCP, Parsers and SQL practice, it is also set when the student opens the solution after
  getting it right, just to compare. That does not say whether they needed help.
- **`hintsShown` goes back to zero** when the student hides the hints (`hideHints` in `CodeUI`, TCP,
  Parsers and SQL practice). Progress does not keep that they saw them.
- **A prediction is `solved` only if it was right**, and "Answer Again" erases the recorded answer
  (`CodeUI/ExerciseSession.answerAgain`). **A SQL question can also be answered again**, and the new
  answer replaces the previous one (`QuizCard`, `answerQuiz`). In both, the mistake does not stay in
  progress after the student gets it right: only the log keeps that they got it wrong.
- **The app only opens a course on a screen the first time** (`Library.pendingRoute`, read once in
  `host(for:)`). `CourseHost` has no way to send an already open course to another screen.
- **The shortcuts `⌃⌘0` to `⌃⌘6`** open All Courses and each course (`LearnThingsApp`).

### The items of each course

| Course | Item | How many | How it is graded |
|---|---|---|---|
| SQL | guide question (`cNN-qN`) | 142 | right choice |
| SQL | guide exercise (`cNN-eN`) | 694 with a grader, 40 without (`check: none`) | database |
| SQL | practice exercise | 34 | database |
| Rust | prediction / write, fix, refactor | 29 / 92 | choice / tests |
| Go | prediction / write, fix, refactor | 20 / 56 | choice / tests |
| Shell | prediction / write, fix, refactor | 18 / 58 | choice / tests |
| Parsers | exercise | 25 | tests |
| TCP | checkpoint | 6 | tests (each takes hours) |

The questions and predictions (209 items) are answered in seconds and need neither PostgreSQL, nor
`rustc`, nor `go`. The exercises with a grader (about 960) take minutes to hours and need each
course's tool.

## Phase 1: the study log

A new piece in `LearnCore` that records what happened with each item, and when. It sits beside each
course's progress and does not replace it: `solved` remains the course's, and the dates, the help used
and the review schedule live in the log.

**File.** There is only one, `Application Support/LearnThings/study-log.json`, valid for both
languages because the ids are the same. Writing is done by `ProgressFile`, with the same delay. The
app writes the log in `prepareToQuit` and before counting the Welcome summaries.

**Model.**

```swift
struct ItemRef: Hashable, Codable { let course: CourseID; let id: String }   // "sql/c03-q2"

struct StudyEntry: Codable {
    var firstSolved: Date?      // nil for items that came from the old progress
    var help: Help              // the help used up to the first correct answer
    var missed: Int             // wrong answers (prediction, question, review)
    var step: Int?              // position on the interval ladder; nil = out of the queue
    var due: Day?               // day of the next review
    var lastReviewed: Day?
    var seeded: Bool            // came from the old progress, without a date
}
enum Help: String, Codable { case none, hints, solution }
```

`Day` is the date of the local calendar (`yyyy-MM-dd`), not a `Date`. The queue is decided by day,
and a raw `Date` makes the item change day when the time zone changes.

The decoder accepts missing fields, like today's `SavedState`. A file that does not decode is set
aside by `ProgressFile` (it already works like that).

**Who records.** The course notifies the log at the moment something happens. The log reaches each
course through `CourseEntry.open`, as one more parameter (a `StudyRecorder` protocol, so tests can
use a fake one). No course reads the log directly from disk. There are three events:

- `hint`: a hint opened (where today `showNextHint` increases `hintsShown`);
- `solution`: the solution opened (where today `openSolution` sets `sawSolution`);
- `solved` or `missed`: where today `solved` becomes `true`, and where an answer comes out wrong.

| Where | `solved` / `missed` |
|---|---|
| `CodeUI/ExerciseSession` (tests and prediction) | tests passed; prediction right or wrong |
| `SQLUI/Exercises/ExerciseSession` | tests passed |
| `SQLUI/Chapter/GuideExerciseCard` (`grade`) | grader approved (`markDone` does not count: it has no grader) |
| `SQLUI/Chapter/QuizCard.choose` | right or wrong choice |
| `ParsersUI/ExerciseSession` | tests passed |
| `TCPUI/CheckpointSession` | tests passed |

The log keeps in `help` the greatest help used **up to the first correct answer**: `hint` raises it
to `.hints`, `solution` raises it to `.solution`, and events after the correct answer are ignored. The
help cannot be read from progress at the moment of the correct answer, because `hideHints` zeroes
`hintsShown`, and the solution opened after getting it right is not help. With the log receiving the
events, neither of the two things matters for new data, and the meaning of progress does not change.

**Resetting a course's progress** (`requestReset`, when the student confirms) also erases that
course's entries in the log.

**Import of the old progress.** It runs once, and the log keeps `seededAt`. Each course delivers the
state of its items (`CourseEntry.studyItems`, off the main thread like `summary`), reading **both**
language files. An item solved in either of the two becomes an entry with `seeded = true`,
`firstSolved = nil` and `help` approximated from progress. In the courses where `sawSolution` may have
been set after the correct answer, it counts as `.hints`, and not as `.solution`: it is better to
underestimate the help than to fill the weak spots with false positives. A prediction answered wrong
or a question with the wrong choice becomes `missed = 1`.

**Files:** `LearnCore/StudyLog.swift` (model, file, import), `LearnCore/StudySchedule.swift` (phase 3,
but the ladder can be born here), `LearnUI/CourseHost.swift` (contract), `LearnThings/Library.swift`
and `Courses.swift`, and the six call sites. Since it goes past five files, the phase splits in two:
**1a**, `LearnCore`, the contract and the tests; **1b**, wiring up the courses.

## Phase 2: weak spots

**Definition.** An item is a weak spot if it was solved with `help != .none` or if `missed > 0`. It
stops being one when it is answered right twice in a row in review (phase 3). Redoing it in the course
does not count: the course does not distinguish a redone exercise from one that just ran the tests
again. That is why only items that come back in review get in: a TCP checkpoint or a guide exercise
without a grader (`.never`) would never be answered right there and would stay on the list forever.

**Where it shows.** In All Courses, in a section below the header and above the cards: the total and
the first items, grouped by course, with the reason ("saw the solution", "used 2 hints", "got the
prediction wrong"). "See all" opens the full list in the detail, through a new sidebar item, below All
Courses.

**Opening the item.** Clicking opens the course on the item. For that the contract gains
`CourseHost.reveal(item: String)`: the course knows the screen and the anchor of each of its items (a
SQL guide exercise is `chapter:cNN` with the anchor `cNN-eN`; a Rust prediction is `exercise:<id>`).
`Library` opens the course (`open`) and calls `reveal`, which also works if the course was already
open. The `-route` with `pendingRoute` stays as it is.

**Titles.** `studyItems` brings each item's title in the language, as the summary's `CourseItem`
already does.

## Phase 3: the day's review

**What goes in (decided, see 1).** This phase takes only the SQL questions and the Rust, Go and Shell
predictions: 209 items answered on the review screen itself, without opening the course and without
depending on the installed tool. The exercises with a grader are left for phase 4.

**The ladder.** The intervals are 1, 3, 7, 21 and 60 days. An item enters the queue (`step = 0`,
`due = tomorrow`) on the first correct answer. In review:

- **got it right**: `step + 1`, and `due` becomes today plus the interval of that rung;
- **got it wrong**: `step = 0`, `due = tomorrow`, `missed + 1` (and the item becomes a weak spot).

After the last rung, the item keeps coming back every 120 days (decided, see 3). The ladder is a pure
function (`StudySchedule.apply`), tested without a clock. An imported item starts at rung 0, and the
day it entered review is kept in `introduced`.

**The day's queue.**

1. Items with `due <= today`, from the most overdue to the most recent.
2. Imported items (`seeded`) not yet in the queue, weak spots first, enter at most 5 per day. Without
   that, the first day would have 200 items.
3. The day's total has a limit of 15 (decided, see 2). Whatever goes over the limit is left for
   tomorrow, with no penalty.
4. The courses interleave: two items of the same course only come in a row when no other is left.

The limits discount what has already been reviewed today (`lastReviewed`, `introduced`): without
that, the sidebar count would fill up again at each answer. The session queue is taken when the screen
opens and does not change while the student reviews; going out to the course ("Open in Course") and
coming back continues from where it stopped. The link only appears after the answer, because in the
course the item is answered, with the right answer.

**The screen.** "N items to review today" is the first section of All Courses, with the "Start Review"
button. Review also gains a sidebar item with the day's number, and the shortcut `⌃⌘R` (decided,
see 4). In review one card appears at a time, with the course badge and "3 of 12" at the top:

- **SQL question**: the statement and the choices; after choosing, right or wrong and the "Why". The
  text is HTML, drawn by `LearnUI`'s `RichTextView` with the SQL style.
- **Prediction**: the code (with the course highlighting, read-only), the options and, after choosing,
  the answer and the `explanation`. The program does not run here: the right answer was already
  checked in the package tests against the real tool.

`1` to `4` picks the choice and `Return` moves to the next card. At the end a summary appears: how
many were right, those that come back tomorrow and when the next review is. Each course delivers a
deck (`CourseEntry.reviewDeck`, `ReviewDeck` protocol: choices, whether the pick is right, the card),
reusing its own pieces (`QuizBody` in SQL, `OptionRow` in the programming courses), and the app only
builds the sequence and keeps the pick.

**Language.** Review appears in the app's language. Switching the language midway redraws the current
card in the other language, and the answer already given stays valid.

**Route.** `-route review` opens review, for screenshots and tests.

## Phase 4: redoing exercises in review

An exercise with a grader that reaches the queue opens in the course in **review mode**: the editor
starts from the starter code in a separate draft, and the `code` saved in progress does not change.
There are three outcomes:

- passed the tests without hints: **right**;
- passed with hints: **hard**, stays on the same rung and `due` becomes today plus the current
  interval;
- opened the solution or gave up: **wrong**.

This needs support in four sessions (`CodeUI`, SQL practice, the SQL guide and Parsers). The app
passes the course a `ReviewRun` (`CourseHost.review(item:run:)`, in `LearnUI`): the course only
reports "opened a hint", "opened the solution" and "passed", and the run decides the outcome. The
`ReviewBanner` at the top of the exercise has Give Up and Back to Review (leaving without an answer
leaves the item pending). In the SQL guide the card keeps state in its own view, so the review draft
lives in `CourseModel` (`GuideReview`). On the review screen, the card of an exercise has "Redo in
Course" and "Skip": a skipped item stays in today's review, and the summary offers to go back to the
skipped ones. The 40 SQL guide exercises without a grader and the 6 TCP checkpoints stay out: the
former have no way to come out right or wrong, and the latter take hours.

Since there are about 960 items, their entry into the queue follows the same rule as the imported ones
(at most 5 new per day), and they take up at most half of the daily limit, so that review does not
become a two-hour session.

## Tests and verification

- `StudySchedule`: the ladder, the mistakes, the daily limit, the gradual entry of imported items and
  the interleaving of courses, with fixed days.
- `StudyLog`: decode a file without new fields; import from sample progress files in both languages,
  including an item solved only in English; reset a course.
- The call sites: one test per course that solving records `firstSolved` and the right `help`.
- The screen: screenshots in light and dark, in Portuguese and English, at the default and minimum
  size, with `-route review` and `-route library`, as in step 7 of `PLAN.md`.

## Out of scope

Widget and notification of "N to review", streak of consecutive days, iCloud sync and adaptive
algorithms (SM-2, FSRS). The fixed ladder solves the first problem, and the log already keeps what a
better algorithm would need later.

## Decisions

Approved as recommended, on December 14, 2026.

1. **Phase 3 with only questions and predictions?** I recommend yes. They are 209 quick items, which
   do not depend on an installed tool, and it lets us validate the ladder and the screen before
   touching the four exercise sessions.
2. **Daily limit.** I recommend 15, fixed. The app does not have a Settings window yet, and creating
   one just for this is not worth it now. If 15 turns out to be too few or too many, it becomes a menu
   option.
3. **After 60 days.** I recommend continuing every 120 days. Taking the item out of the queue for good
   is tempting, but memory errors show up precisely after months.
4. **Shortcut.** I recommend `⌃⌘R`, next to the `⌃⌘0` to `⌃⌘6` that already switch screens in the
   app. Today no menu uses `R` (run is `⌘Return`).
