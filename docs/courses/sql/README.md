<h1 align="center">Learn SQL</h1>

<p align="center"><em>from the query to the disk</em></p>

<p align="center"><strong>English</strong> · <a href="README.pt-BR.md">Português</a></p>

<p align="center">
A SQL course that runs on a real PostgreSQL 18, from the relational model to indexes, plans, MVCC and locks.<br>
Every example in the text runs against the course's database, every exercise is graded against a reference solution,<br>
and the labs show the planner and two concurrent transactions from the inside.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-26%2B-black?logo=apple" alt="macOS 26+">
  <img src="https://img.shields.io/badge/Swift-6.2-F05138?logo=swift&logoColor=white" alt="Swift 6.2">
  <img src="https://img.shields.io/badge/SwiftUI-Liquid%20Glass-0A84FF" alt="SwiftUI">
  <img src="https://img.shields.io/badge/PostgreSQL-18-4169E1?logo=postgresql&logoColor=white" alt="PostgreSQL 18">
</p>

Part of [Learn Things](../../../README.md), ten hands-on courses in one macOS app.

![Chapter 5, JOINs in depth: the first section, with a figure of the product and the filter, and the chapter's sections and exercises in the panel](../../screenshots/sql.png)

## What's inside

- **A guide of 33 chapters in 8 parts**, 356 sections, from the relational model and DDL to storage, B+trees, the system catalog, replication and OLAP.
- **1,449 runnable examples** in the text, each with **Run** and, when it has a query to measure, **Explain plan**.
- **755 exercises inside the chapters**, 721 of them graded automatically, plus **150 questions** with the reasoning behind the right answer and 31 recorded labs of two or three sessions.
- **154 figures**, 149 of which you operate: split a leaf of a B+tree, compact an LSM-tree, order the columns of an index, lose the answer of a commit, move a leader from one server to the other.
- **34 practice exercises** in 4 modules, with 179 tests that compare your result, the database state or the plan with the reference solution's.
- **Execution plan:** `EXPLAIN (ANALYZE, BUFFERS)` drawn as a tree, with indexes and planner settings you switch off and on.
- **Concurrency lab:** two real sessions on the same rows, 5 scenarios at three isolation levels, plus a free mode.
- **Query editor** and **Store schema**, both on `loja`, the course's sample store: 8 tables, 13 extensions.

The tables and columns of `loja` keep their Portuguese names in both languages, because the SQL of the examples and exercises is the same; in English, the schema screen says what each table holds.

## The guide

Chapters are written to be read. The body sits in a serif reading column; code, figures and tables take the full width. The panel on the right lists the chapter's sections and its exercises, with what you have solved.

| Part | Chapters | Examples | Exercises |
| --- | --- | --- | --- |
| Fundamentals | The relational model, DDL, DML, the logical order of execution | 198 | 94 |
| Advanced queries | JOINs, aggregation, subqueries and CTEs, window functions, set operations, JSONB, arrays, full-text search and ranges | 295 | 164 |
| Modeling | Normalization, modeling patterns, antipatterns | 140 | 87 |
| Performance | Indexes, the planner and EXPLAIN, practical optimization, partitioning and sharding | 189 | 94 |
| Concurrency and transactions | ACID and isolation levels, MVCC, locks | 86 | 53 |
| DBMS internals | The path of a query, storage (pages, heap, TOAST, WAL), B+tree, LSM and columnar, execution models and join algorithms, the system catalog | 258 | 117 |
| Programmability and operations | Functions, procedures and triggers, views, security, zero-downtime migrations, replication and backup, SQL in the application | 198 | 96 |
| Ecosystem | Dialects (PostgreSQL, MySQL, SQLite, SQL Server), the analytical world (OLAP) | 85 | 50 |

An example's badge says what happens to its changes: *rolled back* (most of them run between `BEGIN` and `ROLLBACK`, so you can edit and rerun freely), *writes to DB* (it ends in `COMMIT`, and **Database ▸ Reset the loja Database…** puts things back) or *script manages tx* (the script has its own `BEGIN`/`COMMIT` or a command that can't run in a transaction). If you add to a *rolled back* example something a rollback can't undo, such as a `VACUUM`, it runs on a disposable copy of `loja`, and the result says so. 184 examples end on purpose with an error, and the card says which one. Chapters that need tables of their own run in their own schema, with `loja` right behind it on the `search_path`.

The labs in chapters 18 to 20 (isolation levels, MVCC, locks) and in a few later ones are recordings of sessions A, B and sometimes C on the same database. **Play** or **Next step** replays them one statement at a time, with what each session saw and who waited for whom.

## Exercises in the text

![Customers and paid orders, an exercise in chapter 5: the task, the starter code in the editor, Check, the hints and Show solution](../../screenshots/courses/sql/guide-exercise.png)

Each exercise in a chapter has a task, a difficulty from 1 to 3, hints that open one at a time and the solution, which asks before showing itself. **Check** (⌘↩ in the editor) grades it in one of four ways: the rows of your query against the solution's (459 exercises), the database state after your script, checked by a verification query (129), the nodes of the plan `EXPLAIN` gives for a target query (62), or the error you were asked to trigger, by its SQLSTATE (71). The other 34 are open-ended and have **Mark as done**. Questions take an answer and then show why.

## Practice

![Orders per customer, including zero, run with the starter code: the four tests fail, and the first one shows the expected and actual rows side by side](../../screenshots/courses/sql/exercise.png)

The practice exercises are in the sidebar, under **Exercises**. The panel on the right has the task, the expected columns and whether row order counts, how the tests run, the matching passage of the guide and three hints; the arrows in the toolbar go to the previous and the next exercise, and the eye opens the solution. **Test** (⌘↩) runs every test, each with its own scenario: the original database, or a setup that adds a customer with no orders, cancels all of one customer's orders, and so on. A failed test shows the expected and actual rows side by side, with what is missing, what is extra and where the order first differs. **Try it** runs your code in a test's scenario and shows the whole output and the plan. On a Mac with Apple Intelligence, **Explain** next to a failure asks the on-device model what went wrong.

| Module | Exercises | Tests | Some of them |
| --- | --- | --- | --- |
| Query fundamentals | 9 | 42 | Low stock, Without the welcome coupon, Orders per customer, including zero |
| Advanced queries | 11 | 43 | The best sellers in each category, Org chart, Consecutive months of purchases |
| Writing and modeling | 8 | 66 | A sales tally with UPSERT, A coupons table with rules, Bookings that don't overlap |
| Performance | 6 | 28 | An account statement from the index alone, Leave the column alone, The next page without OFFSET |

The tests compare result rows (97), the state left by your code (32), what the database accepts or refuses afterwards (39), the plan (9) and the number of statements (2). The Performance module runs on chapter 16's tables, with 120,000 sales and 20,000 users, so the plan only changes when the index is right.

## Execution plan

![Execution plan of the sample query: the tree of nodes with estimated and actual rows and time, and the indexes and planner settings in the panel](../../screenshots/courses/sql/plan.png)

**Execution plan** measures a query with `EXPLAIN (ANALYZE, BUFFERS)` and draws the tree to be read from the inside out. Each node shows estimated and actual rows, how many times it ran, its own time and the cumulative time, and flags an estimate off by 10× or more. The panel lists the indexes of the tables the query reads, each one a switch, and sets `work_mem`, `random_page_cost` and five `enable_*` settings (hash join, merge join, nested loop, sequential scan, index scan). Everything applies with `SET LOCAL` in a transaction that is rolled back, so a dropped index comes back on its own.

## Concurrency lab

![Concurrency lab in the Selling the same product scenario: session B waits for the lock A holds, with the row versions read from the table page](../../screenshots/courses/sql/concurrency.png)

Two real connections to the course's PostgreSQL run a scenario one step at a time, at the isolation level you pick: READ COMMITTED, REPEATABLE READ or SERIALIZABLE. When a session blocks, the lab asks `pg_blocking_pids` who holds the lock, and **View pg_locks** lists the locks of both sessions. Below the timeline, the row versions come straight from the table page through `pageinspect`, with `xmin`, `xmax` and `ctid`, including the ones no session can see anymore.

| Scenario | What happens | Chapter |
| --- | --- | --- |
| Selling the same product | two `UPDATE`s on the same row: the second waits | Locks |
| Lost update | both read the stock, compute in the application and write back | ACID and isolation levels |
| Non-repeatable read | the same `SELECT` twice in one transaction, with a restock in between | MVCC |
| Write skew | each session checks a rule and deactivates a different product | ACID and isolation levels |
| Deadlock | A locks product 1, B locks product 2, and each asks for the other | Locks |

The scenarios really write to `loja`; when one finishes or restarts, and when you quit, the lab puts the original values back. In **Free** mode you write both sessions yourself, and what you commit stays.

## Query editor and store schema

**Query editor** runs SQL against `loja` with syntax highlighting, either rolled back at the end or committed. Your own `BEGIN`, `COMMIT`, `ROLLBACK` and savepoints count: when the rollback at the end would hide what they do, as with a change of isolation level, the script runs on a copy, and a `BEGIN` without a `COMMIT` is pointed out. **Explain** measures the plan of the last query. The panel lists the tables with their columns and keys (a click puts a name in the editor) and keeps the last 15 scripts you ran.

![Store schema diagram: the eight loja tables and the foreign keys between them](../../screenshots/courses/sql/schema.png)

**Store schema** reads the catalog: for each table, its columns, keys, indexes with their DDL, constraints, the tables that reference it, its size on disk and a sample of the data, plus the tables of the chapter schemas. The **Diagram** tab draws the tables and their foreign keys.

## The course's PostgreSQL

The first time you open the course it creates its own cluster with the Homebrew `postgres`, in `~/Library/Application Support/LearnThings/sql`, loads `loja` and its extensions, and shows the progress in the sidebar. The server listens only on a Unix socket, with no TCP port, so it doesn't touch any other PostgreSQL you run, and it stops when you quit. It runs without parallel workers, JIT or autovacuum, so plans and statistics match what the text says. Grading never runs in your `loja`: it uses `loja_correcao`, a copy made from a template with `STRATEGY FILE_COPY` and replaced after each grade. **Database ▸ Cancel Running Query** (⌘.) stops a runaway query.

When a new version of the app builds these databases in another way, it builds them again the first time you open the course. What you had written in `loja` goes back to the original; your answers and your progress stay.

## How it's checked

The `SQLCoreTests` start their own PostgreSQL, in `~/Library/Caches/LearnThings/sql-tests`, apart from the student's. They check that:

- in both languages, every practice solution passes all its tests and no starter code does;
- 103 plausible wrong answers, at least two per practice exercise, each fail some test;
- in both languages, every graded exercise in the text passes with its solution, and none accepts `SELECT 1`, the untouched starter code or the solution's own result minus its first row;
- 942 plausible wrong answers to those exercises are refused, and 694 right answers written another way are accepted, at least two for each exercise graded by script, plan or error;
- all 1,449 examples run without an error, or end on the SQLSTATE they announce;
- the English guide has the same chapters, blocks, ids and SQL as the Portuguese one, the concurrency scenarios have the same steps, and links between chapters resolve;
- a script with transaction commands gives the same results, errors and transaction state in the app and on a raw connection;
- the numbers in the figures come from the server or from its own functions;
- script splitting, result comparison, cancellation and loading libpq behave.

```bash
swift test --filter SQLCoreTests
```

The English text is a separate source, checked against the Portuguese passage each translation came from: if one changed, the check lists it as stale and the English build stops.

```bash
node tools/sql/i18n.mjs check
```

## How it's built

- [`Sources/SQLCore`](../../../Sources/SQLCore) runs the server and the connections, splits scripts, grades and loads the content. It opens the Homebrew libpq with `dlopen`, so the app builds and opens without PostgreSQL installed.
- [`Sources/SQLUI`](../../../Sources/SQLUI) has the screens: chapters, exercises, the plan, the concurrency lab, the editor and the schema.
- [`Resources/sql`](../../../Resources/sql) holds the guide, exercises, labs and scenarios in `pt/` and `en/`, and `database.json` with the seed of `loja` and the setup of each chapter.
- The Portuguese content comes from two HTML sources in [`tools/sql/sources`](../../../tools/sql/sources). The guide was written for PGlite, PostgreSQL in the browser; [`tools/sql/native.mjs`](../../../tools/sql/native.mjs) replaces the passages that are false on a real server, each with its exact count of occurrences, and the extractor writes the JSON:

```bash
node tools/sql/extract.mjs
```
