# Learn Things content audit

December 14, 2026 · Revision `8f95ee8` · Brazilian Portuguese and English

## Status of the fixes · December 14, 2026

All 32 points were fixed in PT and EN and merged into `main`. Each reproducible error (A1–A6, M4–M7, M9, M11, M14, M24) first got a failing test or wrong answer, and only then the fix.

| Course | Items | Decisions worth checking |
|---|---|---|
| Parsers | A1, M13, M14, M15, M22 | `-test` now writes progress to a temporary folder; `ProgressStore` moved to `ParsersCore` to be testable. |
| Shell | A2, M4, M5, M18, M23 | Renaming does not overwrite: it warns on stderr, goes on and exits with 1. The grader requires empty stderr from the reference solution. |
| TCP/HTTP | A3, M16, M17 | HEAD handled in the course's `webApp`; the 400/500 responses the student writes still carry a body. |
| Go | A4, A5, M11, M12, M18, M23 | `somar` became a package variable so the test can prove that the halves run together. |
| Rust | A6, M6–M10, M18, M19, M24 | Percentage rounds half up in integers; titles with line breaks are normalized, not rejected. |
| SQL | M1, M2, M20, M21, M23 | The options are reordered at extraction; the stored key is still the original letter, so saved answers are not lost. |
| App and README | M3, B1, B2 | The card shows Start, Continue or Review according to reading, attempt and completion. |

Later, on the same day: the SQL card in All Courses got a second count, that of the guide's exercises (`CourseSummary.secondary`, read by `Guide.exerciseIDs` without decoding the guide's text); the course only shows as Review with both complete.

Visual check in the VM, December 14, 2026: the All Courses cards (Start, Continue and, with all of TCP solved, Review), the sidebar and the SQL Overview at the default and minimum sizes, the letters of a SQL question before and after answering, and the response to HEAD in TCP's HTTP Client, in English and Portuguese. The Go screenshot went into the README. New finding, fixed right after: the English of the SQL guide used a period as the thousands separator in four places (the option "5.000" in chapter 5 and the table of OID ranges in chapter 33). They were texts without letters, which `tools/sql/i18n.mjs` copied from the Portuguese without translating; now a number with a thousands period is also translatable text.

Two readings this audit did not cover, done on the same day. The 31 multi-session labs of SQL: the recordings match the notes of each step, and four stretches of the surrounding prose were wrong (the chapter that explains EvalPlanQual, the last wait of `CREATE INDEX CONCURRENTLY`, which `ALTER TABLE` waits for `pg_dump` and a sentence without a verb). The roughly 300 passages of the guide that talk about other systems, checked against the official documentation and, for SQLite, by running it: ten were outdated or wrong (`EXCEPT` in Oracle 21c, lightweight `UPDATE` in ClickHouse 25.7, Prisma 7's pool, MySQL strict mode on MyISAM, `UPDATE … RETURNING` in MariaDB 13, RCSI versions with Accelerated Database Recovery, MySQL's SQL/JSON functions, DuckDB's columnar storage, storage separation in Redshift). All became fixes in `tools/sql/native.mjs` (today inside `guide.html`), with the English updated. TCP's "Reset Progress", never clicked before, was used in the VM: it erases the progress of the open language and leaves the other one.

## Verdict

I identified **32 review points** in the six courses and in the shared texts. I classified 6 as high priority, 24 as medium and 2 as low. The list gathers reproduced errors, ambiguous instructions and teaching opportunities.

The app teaches well when it lets the student predict a result, run the code and understand the difference. The biggest problem appears when the grader or lab itself contradicts the lesson. **I would fix first the numeric comparison in Parsers, the renaming scripts in Shell and the HTTP simulation.** The first accepts wrong results, the scripts can replace files when reused and the simulator demonstrates a protocol rule backwards.

The second priority is to bring grading closer to the goal of the lesson. A sequential sum passes the goroutines exercise. In Rust, the student can leave out the notification the futures exercise asks for and still pass. These cases show why it is worth testing a deliberately incomplete answer too.

## Scope and method

The counts below are per language. Each version has **119 chapters, guides or readings** and **344 activities on the library cards**. The SQL guide adds 734 exercises inside the chapters. They are not part of the 344, nor are questions, labs and challenges.

| Course | Readings | Activities on the card | What deserves to be kept |
|---|---:|---:|---|
| Go | 17 | 76 | In [Withdrawals](../Resources/go/pt/exercises/saque/main_test.go#L18), a thousand goroutines compete for the same balance. The test checks the total of successes and the final balance. |
| Rust | 25 | 121 | In the [parallel processor](../Resources/rust/pt/exercises/proj-processador/tests.rs#L17), the test checks thread identity, the distribution of files and the result. |
| Shell | 10 chapters and 9 guides | 76 | [Predictions and pipelines](../Tests/ShellCoreTests/CourseTests.swift#L130) compare the answer with real Bash and the last stage with the full execution. |
| SQL | 33 | 34 | [PostgreSQL runs the solutions](../Tests/SQLCoreTests/DatabaseTests.swift#L65). There are 167 cases in the separate practice and 694 exercises with automatic checking in the guide. The other 40 in the guide are manual. |
| Parsers | 15 | 25 | Of the 686 cases, 315 require rejecting an input and 263 check the error position. This teaches how to locate a syntax failure. |
| TCP/HTTP | 5 of TCP and 5 of HTTP | 12 pieces | [The request parser](../Resources/tcp/pt/http/checkpoints/request/tests.ts#L73) receives fragmented data, even byte by byte, with binary and partial bodies. |

The review ran in parallel by course. The 733 JSON files in `Resources` were read without syntax errors or duplicate keys. The order and identifiers of the main readings and activities matched in PT and EN. The editorial review was by sampling, focused on explanations, hints, answer keys and messages that affect what the student learns. I examined the interface texts in the code and in documentation screenshots. There was no visual inspection of all screens and no test with students.

An example of guidance that works well is the [opening of the JOINs chapter](screenshots/pt-BR/sql.png). It announces 11 sections, 60 examples, 30 exercises and 3 questions. All four numbers match the current content. The first query shows how 30 customers and 34 products generate 1,020 pairs, giving the student a concrete result to compare with a filtered JOIN. This format is worth repeating in the long chapters of the other courses.

The reproductions used temporary copies of the exercises and the project's mechanisms. The links point to the PT version when the problem also occurs in EN. The transfer, file and network examples were run with test data. The priorities below are editorial recommendations.

## High priority · fix first

### A1 · Parsers accepts an infinite result for a finite answer

The [numeric comparator](../Resources/parsers/js/shared.js#L37) uses relative tolerance even when one of the values is infinite. So both sides of the comparison become infinite. The [grader](../Resources/parsers/js/harness.js#L47) considers the test passed.

**Reproduction.** In [Binary](../Resources/parsers/pt/exercises.json#L255), I kept the input validation and replaced only the first `return v;` with `return Infinity;`. **13 of 13 tests passed in both languages**, including the input `0`.

**Fix and acceptance.** After the cases of exact equality and `NaN`, require both numbers to be finite before applying the tolerance. Reject infinity against zero, infinity of the opposite sign and infinity inside lists. Keep the rounding tolerance for finite numbers.

### A2 · Shell replaces existing files without warning

In a temporary folder, [Change the extension](../Resources/shell/pt/exercises/troca-extensao/solution.sh#L9) replaced the content of `a.md` with that of `a.txt` and renamed the directory `pasta.txt` to `pasta.md`. [From .jpeg to .jpg](../Resources/shell/pt/exercises/renomear-recursivo/solution.sh#L3) replaced `a.jpg` with `a.jpeg`. Both ended with code 0.

**Risk.** The lab uses temporary files. Loss of content becomes relevant when the student reuses the answer key in a folder of their own. The statements leave the collision policy open.

**Fix and acceptance.** Specify that only regular files should change and that an existing destination should be preserved. Test source and destination with different contents, a directory with the extension being looked for and a failed move. Only announce success after confirming the swap.

### A3 · The response to HEAD contains the same body as GET

The [reading](../Resources/tcp/pt/http/readings/http-respostas.md#L29) correctly explains the [HEAD rule in RFC 9110](https://www.rfc-editor.org/rfc/rfc9110.html#section-9.3.2). The [pocket network server](../Resources/tcp/js/net.ts#L219) writes the body anyway. In the `http-custom` scenario, I sent `HEAD / HTTP/1.1` with `Host: web` and repeated with `GET`. In both methods I received 200 and **226 bytes of body in PT, 231 in EN**.

**Fix and acceptance.** In HEAD, keep the applicable headers and send zero bytes of body. Tell the [response reader](../Sources/TCPUI/HTTPLab.swift#L83) the method so that a [legitimate Content-Length](../Sources/TCPCore/HTTPMessage.swift#L143) does not raise the incomplete body warning. Test the home page, a missing resource and the streaming route.

### A4 · Go teaches an incomplete rule about closed channels

The [channels chapter](../Resources/go/pt/chapters/canais.md#L86) says that, after closing, a read returns zero immediately. The example right below prints `7 true` first and only then `0 false`. It is the difference between a closed channel with pending data and a closed channel that is already empty, per the [Go specification](https://go.dev/ref/spec#Receive_operator).

**Suggested text.** "After closing the channel, you can still receive the values that stayed in the buffer. Once it empties, each read returns the type's zero value and `ok == false`." Keep the example and ask the student to predict both lines. It is also worth qualifying the [rule about deadlock](../Resources/go/pt/chapters/canais.md#L64). In the example itself, with a single send before the read, capacity 1 is already enough for the program to finish.

### A5 · Go accepts the sum without concurrency

[Adding up in two halves](../Resources/go/pt/exercises/soma-paralela/exercise.json#L5) asks for two goroutines and a channel. Replacing the incomplete body with `return somar(v)` in PT or `return sum(v)` in EN passed the [three tests](../Resources/go/pt/exercises/soma-paralela/main_test.go#L6). All of them check the total.

**Fix and acceptance.** Make the partial sum function replaceable by the test. Verify that both halves started before releasing the results, with a time limit to end a sequential implementation. To assess the use of the channel, ask for an interface that exposes it or distinguish in the feedback the requirements reviewed by the student. Include the sequential version in the set of wrong answers.

### A6 · Rust accepts a Future that never notifies the executor

The [statement](../Resources/rust/pt/exercises/executar-futuro/exercise.json#L5) requires `wake_by_ref()`. Removing only that call, the [two tests](../Resources/rust/pt/exercises/executar-futuro/tests.rs#L3) passed in PT and EN. The [reference loop](../Resources/rust/pt/exercises/executar-futuro/solution.rs#L24) uses `Waker::noop()` and polls the future again without waiting for the notification.

**Fix and acceptance.** Test `poll` directly with a waker that counts notifications. Require the notification at each wait the statement provides for and fail the version without it. Identify the [chapter's executor](../Resources/rust/pt/chapters/async-tokio.md#L25) as a demonstration of repeated polling. The [Future documentation](https://doc.rust-lang.org/std/future/trait.Future.html#tymethod.poll) explains why an executor should wait for the signal.

## Medium priority · align statement, example and answer key

### SQL

**M1 · Ordering ignored in "The São Paulo shard".** [Exercise c17-e16](../tools/sql/sources/guide.html#L15107) asks for descending percentage. The solution ends at `GROUP BY c.uf` and the delivered content has `ordered=false`. The [grader](../Sources/SQLCore/SQL/Compare.swift#L114) ignores order in this mode. The distribution computed from the [course database](../Resources/sql/database.json) shows a real tie between MG and RS, with 17 orders each. Specify the tiebreak by state (UF), add `ORDER BY pct DESC, uf ASC`, turn the check on and test an ascending answer. The [PostgreSQL manual](https://www.postgresql.org/docs/18/queries-order.html) explains why the order without explicit sorting is undefined.

**M2 · Quantity or amount in the two most recent orders?** In [ultimos-pedidos](../tools/sql/sources/exercises.mjs), "total de itens" ("item total") suggests a count. The solution adds up quantity times unit price. In the [test case](../tools/sql/sources/exercises.mjs) with two units of 89.90, the result is 179.80. Ask for "the total value of the items of each order, adding quantity × unit price, or zero if there are no items". Also adjust the [English text](../tools/sql/translations/en/exercises.json#L1028).

**M3 · The documentation promises that all changes are rolled back.** The texts in [Portuguese](../README.pt-BR.md#L30) and [English](../README.md#L30) say that all examples are undone. There are five examples with `mode=commit` in [chapter 28](../tools/sql/sources/guide.html#L25348), from `c28-x27` to `x29`, plus `x33` and `x34`. The [executor](../Sources/SQLCore/SQL/ScriptRunner.swift#L72) also identifies scripts that manage transactions. Reuse the distinction the [interface already makes](../Sources/SQLUI/Chapter/ExampleCard.swift#L76). Suggestion for the README: "Most examples are rolled back at the end. Check each block's notice to know whether the changes stay in the course database."

### Shell

**M4 · Decimal grades with a leading zero.** In [Student status](../Resources/shell/pt/exercises/situacao-do-aluno/solution.sh#L4), `070` resulted in a retake, `0101` passed with code 0 and `08` produced three arithmetic diagnostics. The [hint](../Resources/shell/pt/exercises/situacao-do-aluno/exercise.json#L7) accepts digit sequences, but [Bash interprets the leading zero as octal](https://www.gnu.org/software/bash/manual/bash.pdf#page=114). Validate the digits, normalize to base 10 and check the range. Expect a pass for 070, a range error for 0101 and a fail without diagnostics for 08.

**M5 · The configuration value changes during the substitution.** In [Change a config value](../Resources/shell/pt/exercises/muda-valor/solution.sh#L11), replacing `nome = loja` with the value `P&D` wrote `nome = Pnome = lojaD` with code 0. The `&` was interpreted by sed. Treat the key and the new value as literal text, explain the escapes and include in the tests `&`, backslash, the `|` delimiter and paths with `/`.

### Rust

**M6 · The banking project can debit before failing.** The [statement](../Resources/rust/pt/exercises/proj-banco/exercise.json#L5) asks for an atomic transfer. With source equal to 1 and destination equal to `i64::MAX`, transferring 1 in debug mode caused an overflow in the [credit](../Resources/rust/pt/exercises/proj-banco/solution.rs#L64). On catching the panic, the source was at zero, the destination intact and the history without the transfer. Check the credit with `checked_add` before modifying the accounts. Test that the failure returns an error, preserves both balances and keeps the history. Apply the same validation to deposits.

**M7 · Fibonacci computes one position beyond the requested one.** [The loop](../Resources/rust/pt/exercises/fibonacci/solution.rs#L4) computes F94 to return F93 and failed with overflow in debug mode. F93 is `12_200_160_415_121_876_738` and fits in `u64`. The [largest test](../Resources/rust/pt/exercises/fibonacci/tests.rs#L29) uses 90. Document the range up to 93, handle zero, iterate from 1 to just before n and return the current term. Update the hints and test 0, 1, 92 and 93.

**M8 · Rounding on ties.** The [solution](../Resources/rust/pt/exercises/porcentagem/solution.rs#L5) returned 14 and 28 for 29/200 and 57/200. The exact percentages are 14.5 and 28.5. The [statement](../Resources/rust/pt/exercises/porcentagem/exercise.json#L5) does not define ties and the hint uses `.round()`. If the intent is to round halves up, make the criterion explicit and compute in integers with `u64` intermediates, preserving the case of a zero total. To keep the focus on conversions, it is worth showing both approaches and explaining the difference.

**M9 · A valid task does not survive export.** The [answer key](../Resources/rust/pt/exercises/proj-tarefas/solution.rs#L19) accepts the title `A\nB` with an internal line break. [Export](../Resources/rust/pt/exercises/proj-tarefas/solution.rs#L48) creates two lines and reimporting returns `Err(2)`. Define whether internal breaks are rejected or normalized. For every accepted title, test the round trip preserving ID, state and normalized title.

**M10 · English hints use names absent from the starter file.** In [Parallel processor](../Resources/rust/en/exercises/proj-processador/exercise.json#L7), the hint uses `files` and the [parameter](../Resources/rust/en/exercises/proj-processador/starter.rs#L12) is `arquivos`. In [Heterogeneous rule pipeline](../Resources/rust/en/exercises/despacho-dinamico/exercise.json#L8), the hint uses `amount` and the [parameter](../Resources/rust/en/exercises/despacho-dinamico/starter.rs#L16) is `valor`. Copying the expressions results in `E0425`. Align the identifiers of the starter code, the hints and the solution in EN and compile the suggested snippets in the real scope.

### Go

**M11 · A meeting of zero duration shows up as a conflict.** [Sobrepoe](../Resources/go/pt/exercises/intervalo/solution.go#L15) returned `true` for `[570,570)` inside `[540,600)`. The first meeting occupies no minute at all. The [statement](../Resources/go/pt/exercises/intervalo/exercise.json#L5) does not exclude this case. Make the precondition of positive duration explicit or compare the largest start with the smallest end. Include the empty interval in both directions.

**M12 · Shipping without else asks for a refactoring different from the one demonstrated.** The [text and the reason for the restriction](../Resources/go/pt/exercises/frete/exercise.json#L5) ask for one return per rule. The hints and the [solution](../Resources/go/pt/exercises/frete/solution.go#L5) do an early return, adjust the rate and return at the end. A consistent instruction would be "Return zero immediately if the weight is not positive. Compute the rate and the surcharge without using else."

### Parsers

**M13 · The lookup table teaches that the cursor always advances.** The [table](../Resources/parsers/pt/library-page.json#L39) groups `next()` and `skipWs()`. In the [Scanner](../Resources/parsers/js/scanner.js#L71), the first consumes one character or throws at the end. The [second](../Resources/parsers/js/scanner.js#L112) consumes zero or more spaces, tabs and line breaks. Separate the rows and show the position before and after `skipWs()` on `abc` and on `  abc`. This helps prevent loops that repeat without advancing.

**M14 · The JSON answer key loses a key.** [The contract](../Resources/parsers/pt/exercises.json#L3263) promises a result equivalent to `JSON.parse`. For `{"__proto__":1}`, the [solution](../Resources/parsers/pt/exercises.json#L3273) returned an object with no own keys. Create own, enumerable data properties when reading the pairs. Compare keys and values with the expected result, including in nested objects.

**M15 · The mini-language identifier has a different rule.** The [grammar](../Resources/parsers/pt/exercises.json#L5381) refers to the [calculator](../Resources/parsers/pt/exercises.json#L3048), which requires an initial letter. The mini-language code, however, accepts `let _x=1; print _x;` and produces `["1"]`. Write out the mini-language rule explicitly and include this case in both activities to make the difference clear.

### TCP/HTTP

**M16 · The text mixes the rules of the exercise with those of the protocol.** The [request line reading](../Resources/tcp/pt/http/checkpoints/requestline/checkpoint.json#L14) suggests that `*` would be rejected, but the [test](../Resources/tcp/pt/http/checkpoints/requestline/tests.ts#L83) asks for `OPTIONS *`. Explain separately that the accepted version is HTTP/1.1 and that the exercise accepts any non-empty target without spaces. In the [headers](../Resources/tcp/pt/http/checkpoints/headers/checkpoint.json#L6), state that tolerating spaces before the name is a simplification required by the [test](../Resources/tcp/pt/http/checkpoints/headers/tests.ts#L35). The [RFC 9112 grammar](https://www.rfc-editor.org/rfc/rfc9112.html#section-5) begins with the field name.

**M17 · The trailer example mentions two courses without identifying the reference.** The [Chunked text](../Resources/tcp/pt/http/checkpoints/chunked/checkpoint.json#L14) alternates between SHA-256 and total size. The [local simulation](../Resources/tcp/js/net.ts#L261) sends only `X-Content-Length`. Say "In the Pocket Network, the server adds up the bytes sent and includes the total in the X-Content-Length trailer". If the comparison with another course matters, identify it by name.

## Interface and documentation

| Priority | What the student finds | Recommended adjustment |
|---|---|---|
| Medium · M18 | [Go](../Sources/GoUI/GoCourse.swift#L56), [Rust](../Sources/RustUI/RustCourse.swift#L44) and [Shell](../Sources/ShellUI/ShellCourse.swift#L42) promise Run on every block. Per language there are 10 Go blocks, 9 Rust and 1 Bash marked with `ignore`. The [block bar](../Sources/CodeUI/CodeBlock.swift#L37) only appears on runnable examples. | Explain that illustrative snippets are for reading, that some examples offer Compile and that the 67 prediction activities use [Answer](../Sources/CodeUI/ExerciseSession.swift#L156). |
| Medium · M19 | The [Rust overview](../Sources/RustUI/RustCourse.swift#L37) promises it works entirely without internet. The [Cargo Playground](../Sources/RustCore/RustRunner.swift#L185) only forces offline mode when there are no external dependencies. | Say that local exercises work offline with the tool installed. Cargo projects may need a connection to download dependencies, as in the [Serde example](../Resources/rust/pt/chapters/arquivos-json.md#L45). |
| Medium · M20 | The [library](../Sources/SQLUI/SQLCourse.swift#L14) counts 34 SQL exercises. The [inner bar](../Sources/SQLUI/CourseModel.swift#L187) adds those 34 to 33 chapters. The 734 guide activities are left out of both counts, although they [record the solved state](../Sources/SQLUI/Chapter/GuideExerciseCard.swift#L253). | Identify the card as "Practice · 34 exercises", separate the guide progress and change ["All exercises solved"](../Sources/SQLUI/OverviewView.swift#L137) to "You have finished the 34 practice exercises". |
| Medium · M21 | The [SQL confirmation](../Sources/SQLUI/ContentView.swift#L68) describes what will be erased, but omits that [the file is shared](../Sources/SQLUI/ProgressStore.swift#L80) between PT and EN. In the [programming courses](../Sources/CodeUI/CourseHost.swift#L98), the message warns that the other language is preserved. | Before the confirmation, show "This erases SQL progress in Portuguese and English. The loja database stays intact." |
| Medium · M22 | The [README](../README.pt-BR.md#L75) presents `-test` as a way to run exercises without affecting progress. In [Parsers](../Sources/ParsersUI/ParsersCourse.swift#L30), opening uses the [normal file](../Sources/ParsersUI/CourseModel.swift#L154) and [records the route](../Sources/ParsersUI/ParsersCourse.swift#L63). | Document which courses support it or implement temporary opening in Parsers. Test that the original file stays identical. Found by reading the code, without changing personal progress. |
| Low · B1 | [Both](../README.md#L19) [READMEs](../README.pt-BR.md#L19) say the app opens in the library. Without an explicit route, the [app restores the last course](../Sources/LearnThings/Library.swift#L32). | Explain the first opening, the resume behavior and the ⌃⌘0 shortcut. Include a Go screenshot to complete the six illustrated courses. |
| Low · B2 | The card shows [Start or Continue](../Sources/LearnThings/LibraryView.swift#L217) according to the [number of correct answers](../Sources/LearnUI/CourseHost.swift#L74). Someone who already read a chapter or saved code without solving the first activity still sees Start. [The click](../Sources/LearnThings/LibraryView.swift#L191) opens the course and may restore a screen different from the indicated activity. | Consider reading and attempts when indicating resumption. Distinguish "Resume last screen" from "Next suggested exercise". For a finished course, offer "Review". |

## Two teaching opportunities

**M23 · Vary the position of the correct answer.** In the 142 SQL questions, each with four options, the correct one is A once, B 81 times, C 59 times and D once. Always picking B yields **57% correct**. The distribution repeats in English. The [interface](../Sources/SQLUI/Chapter/QuizCard.swift#L30) shows the file order and [saves the chosen key](../Sources/SQLUI/ProgressStore.swift#L103). In the Go predictions, the first option is never the correct one in 20 questions. In Shell, the last one is never correct in 18.

Review the distribution when publishing the content. To keep old answers, separate the saved identifier from the displayed letter, use a stable order per question in both languages and check whether the explanation cites a specific letter. The concentration is measurable. Its effect on student behavior would still need to be observed.

**M24 · Connect the JSON chapters in Rust and Parsers.** The [Rust example](../Resources/rust/pt/chapters/arquivos-json.md#L74) shows some escapes and the [exercise](../Resources/rust/pt/exercises/json-escapar/exercise.json#L5) adds the tab. The [answer key](../Resources/rust/pt/exercises/json-escapar/solution.rs#L7) satisfies the requested list, but lets a literal carriage return through. For the input `A\rB` with that character, a JSON reader rejected the output in both languages. [RFC 8259](https://www.rfc-editor.org/rfc/rfc8259.html#section-7) requires escaping the control characters from U+0000 to U+001F.

Identify the example as a teaching subset or complete the escapes. As a review activity, ask the student to serialize a text in Rust, pass the result to the JSON parser and check that the original value was recovered. Include quotes, tab, carriage return and an accented character.

## Suggested order for the next reviews

1. **Contain the reproducible errors.** Turn A1 to A6 into regression cases. Each test should demonstrate the current error and pass after the fix. Reuse the [Parsers wrong answer tests](../Tests/ParsersCoreTests/WrongAnswerTests.swift#L29) and the [Shell pattern](../Tests/ShellCoreTests/CourseTests.swift#L99).
2. **Review instructions together with solutions.** For each activity, check that the hint compiles in the starter file, that the answer key satisfies the rules and that at least one plausible answer that ignores the concept is rejected. In SQL, keep sources, translations and generated files in sync.
3. **Test the experience of someone resuming the course.** Make an attempt without getting it right, change the language and go back to the library. Check the labels, the open screen and what the deletion dialog promises. Use disposable profiles to validate deletion.
4. **Preserve the variety of activities.** Keep prediction, implementation, debugging and refactoring. Use the most frequent errors to choose review examples. The current material already offers enough cases for this step.

## Checks performed

- The structural reading covered all JSON in `Resources` and the bilingual indexes of the six tracks. In the SQL guide, 1,451 examples, 734 exercises, 142 questions and 31 lab blocks were counted per language.
- `node tools/sql/i18n.mjs check` confirmed that the translations are in sync and verified 687 interface texts. The command checks the correspondence between versions. Clarity of the statement still depends on editorial review.
- In Node, with Sucrase and the app's scripts, the reference solutions passed 686 of 686 Parsers cases and 165 of 165 TCP/HTTP cases in each language. The additional A1 and A3 tests exposed gaps outside that set.
- The Swift suite (`swift test`) passed entirely at revision `8f95ee8`: 28 SQL tests with real PostgreSQL, in 306 s, and the other targets in a second run with exit 0 and no failure. This result confirms that none of the reproductions above is covered by the current tests. A1, A5 and A6 pass precisely because a wrong answer case is missing.
- The isolated reproductions used Go, Rust in debug mode, macOS Bash and temporary files. The findings about labels and routes come from reading the conditions that select the texts and screens.
