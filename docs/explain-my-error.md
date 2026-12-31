# Explain my error

When the code does not compile or a test fails, an **Explain** button asks the Mac's own language
model (the FoundationModels framework, the same one as Apple Intelligence) for an explanation in
plain language: what the message means, where in the student's code the cause is and what to look at
to fix it. The answer arrives gradually, in the app's language (Portuguese or English), in a card
right below the error. Nothing leaves the Mac.

What motivated it: the errors of the six courses are written for people who already program. A Rust
`E0382 borrow of moved value`, a PostgreSQL `42803 grouping_error` or a `ParseError at position 7`
say what happened, but not why, and the beginner gets stuck there. The error glossary of Rust, Go and
Shell covers the most common cases, with hand-written text; the model's explanation covers the rest,
looking at the actual code.

## Where it shows

Only in the exercises, and only where the failure is in the student's code:

| Course | Compile error | Failing test |
|---|---|---|
| Rust, Go, Shell (`CodeUI/TestPanel`) | the error list that takes over the panel when the file does not compile (or `bash -n` rejects it) | the detail of the chosen test, when it failed or timed out |
| SQL (`SQLUI/Exercises/TestResultsView`) | the "Syntax error on line N" / "Your code raised an error on line N" notice | the open detail of a failing test, next to "Open in Try it" |
| SQL, guide (`GuideVerdictBanner`) | the red banner of Check, when the reason is a PostgreSQL error | the same banner, when the result does not match |
| Parsers (`TestResultsView`) | the "The code does not compile" banner | the open detail of a failing test |
| TCP (`TCPUI/TestPanel`) | the "The file does not compile" notice | the detail of the chosen test, when it failed or timed out |

It does not show:
- **Forbidden word** (Rust, Go, Shell) and **forbidden rule** (SQL): the notice already says what to
  do.
- **App failure** ("The app could not run the tests"): it is not the student's error, and the model
  would invent a cause in the code.
- **Predictions, Scratchpad, chapter examples, labs and Try it**: they have no statement and no test,
  and the explanation would be loose. It can come later (see "Out of scope").
- **Review mode**: it shows the same way. Review is precisely redoing without the solution, and the
  explanation does not hand it over (see "What goes in the request").

## The button

- A small button with the `sparkles` symbol and the text **Explain**, with the tooltip "Explain this
  error with the Mac's on-device model". It sits next to "Go to line N" and in the style of the
  neighboring buttons. How it ended up on each screen:
  - Rust, Go and Shell: to the right of the sentence that opens the list of compile errors; in the
    failing test, below what the test said (`.bordered`, `.small`).
  - SQL, practice: link to the left of "Go to line" in the error notice; in the open test, next to
    "Open in Try it" and "Go to line".
  - SQL, guide: link in the red banner of Check, next to "Show expected result".
  - Parsers: in the "The code does not compile" banner, before "Go to line"; in the open test, next
    to "Open in Try it".
  - TCP: link next to "Go to line" in the compile notice; in the chosen test, between the tape (in
    the checkpoints that have it) and the list of steps.
- One click opens the explanation card right below the error, inside the same panel, and starts
  generating. While the card is open, the button becomes **Hide Explanation**.
- No keyboard shortcut or menu item in this version: each course's Exercise menu arrives through
  `focusedSceneValue`, and a new item in all four costs more than the button is worth. It is in "Out
  of scope".
- **A Mac that will never have the model** (`deviceNotEligible`: Intel Mac, virtual machine): the
  button does not appear. A button that only ever says "can't" is noise on the screen of every
  exercise.
- In the other unavailable cases the button appears, and the card explains why it can't and what to
  do (next section). Whoever turns on Apple Intelligence discovers the feature without reopening the
  app.

## When the model is not available

Availability is read from `SystemLanguageModel.default.availability` on each click (it is cheap and
changes while the app is open: the model finishes downloading, the student turns on Apple
Intelligence). The card shows a clear message, with an amber `exclamationmark.triangle` icon, and
never a raw error:

| Situation | Message (en) | Action |
|---|---|---|
| `appleIntelligenceNotEnabled` | Apple Intelligence is turned off. Turn it on in System Settings › Apple Intelligence & Siri so the Mac's model can explain errors. | "Open Settings" button (opens the Apple Intelligence pane) and "Try Again" |
| `modelNotReady` | The Mac's model is still downloading or getting ready. Try again in a few minutes. | "Try Again" |
| app language not supported (`supportsLocale` false for `pt-BR` or `en`) | The Mac's model doesn't answer in English on this Mac. (The Portuguese one reads "O modelo do Mac não responde em português neste Mac. Troque o idioma do app para inglês para ver a explicação.") | none |
| generation error: context overflow (`exceededContextWindowSize`) | The error and the code are too long for the Mac's model. Try with one error at a time. | "Try Again" |
| `guardrailViolation` or `refusal` | The Mac's model wouldn't answer about this code. | none |
| `rateLimited`, `concurrentRequests` | The Mac's model is busy. Try again in a moment. | "Try Again" |
| `assetsUnavailable` and any other error | The Mac's model couldn't answer right now. | "Try Again" |

Generation errors arrive as `LanguageModelSession.GenerationError` on macOS 26 and as
`LanguageModelError` on 27 (the former is deprecated in the 27 SDK); both are converted into the same
`ExplainProblem`. The Portuguese texts follow the same meaning. The message is stored as **data** (the
enum case), and the text is chosen when drawing: switching the language with the card open switches the
message (gotcha "Language doesn't go in a `@State`").

## What goes in the request

The request has two parts, built by a pure function in `LearnCore` (testable without the model):

**Instructions** (fixed per language and course):
- You are a patient tutor of a *Rust / Go / shell script / SQL (PostgreSQL) / TypeScript* course for
  beginners. Answer in Brazilian Portuguese (or in English).
- Explain in plain language what the error means and what the likely cause is **in the student's
  code**, citing the line.
- Say what to look at or change, but **do not write the whole solution**: at most one line of example
  code. The goal is for the student to fix it on their own.
- Up to 150 words, in simple Markdown (paragraphs, inline `code`, at most one list).
- If you are not sure of the cause, say so instead of inventing.

**Request**, in this order and with these limits (the Mac's model has 4,096 tokens of context, input
and output together; the request stays at up to ~6,000 characters, about 2,000 tokens):
1. **The exercise**: title and statement without Markdown, cut at 800 characters.
2. **The student's code**, with line numbers (`12 │ …`). Up to 120 lines; if it goes past, 40 lines
   around the error line go (or the start of the file, if the error has no line), with `…` marking the
   cut.
3. **What went wrong**, according to the case:
   - *Did not compile*: up to 3 errors (`error` level), each with code (`E0382`, `42601`), message and
     line; in Rust/Go/Shell, the `rendered` (the excerpt with the mark on the column), cut at 1,500
     characters in total. Warnings are left out.
   - *Test failed*: the name of the test, what it calls (`fn double`, `$ bash count.sh -v`), expected
     and actual, the test or panic message with the line, the error output (cut at 600 characters),
     and the differences of output/exit code/files that the panel already shows. In SQL, the first 10
     lines of expected and actual, as tabular text. In TCP, the first step that failed and what was
     expected of it.
   - *Timed out*: the name of the test and the limit, with the infinite loop hint the course already
     gives.

**Left out, on purpose:** the reference solution (the model would hand it over), the hints (the student
chooses when to see them), the test code beyond what the panel shows, and the progress. The ⌘K search
follows the same rule: nothing that becomes a shortcut to the answer.

Each course converts its result (`SuiteOutcome`/`TestResult` from CodeCore, `TestOutcome` from
SQLCore and ParsersCore, `TestResult` from TCPCore) into a common `ErrorReport`, in the course's core
module, so that the tests can reach it.

## The answer

- **Gradually**: `LanguageModelSession.streamResponse(to:)`; each partial replaces the card's text,
  drawn with LearnUI's `MarkdownText`. While generating, a small `ProgressView` and the **Stop**
  button.
- **A new session on each request**, without history: each error is independent, and a history would
  eat the context.
- **One explanation at a time in the app.** Asking for another cancels the previous one.
- The card is a discreet surface (`card`, like `Notice`), not glass, with the title "Explanation" and,
  in the footer, in gray: "Written by the Mac's on-device model, without the internet. It can be wrong:
  check it against the original message." After finishing, **Explain Again** generates another.
- **When it goes away**: when running the tests again (the error may no longer exist), when switching
  exercise, when switching language (the explanation was generated in the other language; the button
  comes back) and when choosing another test in the list (each test has its own error). Editing the
  code does **not** erase it: the student reads the explanation while fixing. This also applies to the
  run that editing triggers by itself (Parsers' "Run on edit", and the new run after one that already
  passed something in the other courses): only the run the student asks for closes the explanation. If
  the automatic run fixes the test, the explanation goes away with the error.
- **Nothing is saved.** The explanation does not go into progress, the study log or disk. Asking for an
  explanation does not count as a hint in weak spots: it is reading the error better, not seeing part
  of the answer.

## Privacy

- Only `SystemLanguageModel` (on device). The macOS 27 SDK also has
  `PrivateCloudComputeLanguageModel`, which sends the request to Apple's servers: **it is not used**. A
  test reads the source code and fails if that name appears in `Sources/`.
- No network calls, no logs with the student's code, nothing saved (previous section).
- The card footer says "without the internet", and the README tells how the feature works.

## Testing without Apple Intelligence

The VM does not have Apple Intelligence (it is `deviceNotEligible`), and Anderson's Mac should not
open the app for testing. To see each state on screen:

- Launch argument **`-explain <state>`** (new field in `LaunchOptions`, with a case in
  `LaunchOptionsTests`): `off` (Apple Intelligence off), `not-ready`, `language`, `ineligible`,
  `error` and `fake`. `fake` answers with a fixed text in the app's language, one word every 40 ms, to
  see the card filling up, Stop and Explain Again.
- The tests cover: building the request (instructions in the right language and with the language name,
  statement and code cut at the limits, window around the error line, up to 3 errors, no solution and
  no hints, failing test with expected/actual), converting each course's result into `ErrorReport`, the
  map from availability and errors to messages in both languages, and the flow of the explanation model
  with a fake model (partials arrive in order, Stop cancels, a second request cancels the first,
  unavailable does not call the model).
- **The real path, with the Mac's model answering, cannot be seen in the VM**: only the tests and, if
  Anderson wants, one click from them on their Mac.

## Where the code lives

- `LearnCore/ErrorExplanation.swift`: `ErrorReport` (course, exercise, statement, code, failure),
  `ExplainPrompt` (instructions and request), `ExplainAvailability` and `ExplainProblem` with the texts.
- `LearnCore/ErrorExplainer.swift`: the `@Observable` model (generating, done, stopped, problem;
  partial text; stop) and the `ExplanationModel` protocol, with the FoundationModels implementation and
  the scripted one of `-explain`.
- `LearnUI/ExplainViews.swift`: `ExplainButton` and `ExplanationCard`.
- The `ErrorExplainer` is created once by the app and put in the environment, like the language.
- In each course: the conversion to `ErrorReport` in the core module (`CodeCore/ErrorReport+Code`,
  `SQLCore/SQL/ErrorReport+SQL`, `ParsersCore/ErrorReport+Parsers`, `TCPCore/ErrorReport+TCP`), and the
  button and the card on the screens in the "Where it shows" table. Each exercise's session provides the
  `explainScope` (course, exercise and number of the requested run), applied with `.explainScope` on the
  exercise screen.

## Phases

1. **Core and programming courses:** `ErrorReport`, `ExplainPrompt`, `ErrorExplainer`, `-explain`,
   `ExplainButton` and `ExplanationCard`; Rust, Go and Shell (compile error and failing test). Tests of
   the request, the availability and the flow. In the VM: the states `fake`, `off`, `not-ready`,
   `language` and `ineligible` (no button) on one exercise of each course; dark and light, default and
   minimum, en and pt.
2. **SQL and Parsers:** practice exercises, SQL guide and Parsers, with their conversions and tests.
   In the VM, with PostgreSQL up: syntax error, execution error and result mismatch in SQL; does not
   compile and rejected test in Parsers.
3. **TCP and wrap-up:** TCP and HTTP checkpoints; README in both languages, `gotchas.md`, `PLAN.md` and
   the skill's note.

## Out of scope

- Explaining in the Scratchpad, in the chapter examples, in predictions and in labs.
- Menu item and keyboard shortcut.
- Talking with the model (asking again about the same explanation).
- Saving explanations, or counting the request in the study log.
- Using Private Cloud Compute or any model off the Mac.
- Picking another vendor's model when Apple's does not exist.

## Decisions

Approved as recommended, on December 14, 2026.

1. **Where does the button go?** I recommend next to each error, beside "Go to line", and the
   explanation in a card right below, in the same panel. In the right panel (inspector) it would be far
   from the error and hidden when the panel is closed.
2. **Mac without the model (`deviceNotEligible`): hide the button?** I recommend hiding it. In the
   other unavailable cases, show it and explain in the card.
3. **Send the reference solution so the model gives a better explanation?** I recommend no: the small
   model would copy it into the answer. Only the statement, the student's code and the error.
4. **Does asking for an explanation count as a hint in the log (weak spots)?** I recommend no.
5. **Does the explanation go away when editing the code?** I recommend no; it goes away when running
   again, when switching test, exercise or language.
6. **Does the SQL guide (Check) come in too?** I recommend yes, in phase 2: it is the same student
   stuck on the same kind of error.
