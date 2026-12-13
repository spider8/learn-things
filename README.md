# Learn Things

[Português](README.pt-BR.md)

![All Courses: the six courses and their progress](docs/screenshots/library.png)

A native macOS app with six hands-on programming courses in one window. Each course pairs
reading with a lab where your code runs and gets graded by tests:

| Course | What you build or practice | Lab |
|---|---|---|
| **Build Your TCP** | a TCP/IP stack and an HTTP client, piece by piece, in TypeScript | Pocket Network, Sender, Challenges |
| **Learn SQL** | SQL from the relational model to indexes, plans and concurrency, on a real PostgreSQL | runnable examples, plan and concurrency labs |
| **Parsers** | grammars and the main parsing techniques, from recursive descent to Earley | animated diagrams, parsing bench, scanner library |
| **Learn Rust** | Rust with the compiler at your side | exercises, predictions, a Cargo playground |
| **Learn Go** | Go with the compiler at your side | exercises, predictions, a playground |
| **Learn Shell** | shell scripts, from `printf` to functions | exercises, pipelines step by step, a playground |

The app opens on **All Courses**, with each course's progress and where to continue. Inside a
course, the course picker at the top of the sidebar switches to another course or goes back to
All Courses (⌃⌘0, ⌃⌘1 to ⌃⌘6). Every course is in English and Brazilian Portuguese; the
**Language** menu switches all of them at once.

Learn Things merges six apps that used to ship separately (Build Your TCP, Learn SQL, Parsers,
Learn Rust, Learn Go, Learn Shell). Each course keeps its own screens and lab; what they did the
same way is shared.

## Inside the courses

**Build Your TCP.** The Pocket Network replays a scenario step by step, with your pieces or the reference ones.

![Build Your TCP](docs/screenshots/tcp.png)

**Learn SQL.** Every example runs on the course's own PostgreSQL, rolled back at the end.

![Learn SQL](docs/screenshots/sql.png)

**Parsers.** Chapters on each technique, with the grammar you are editing in the sidebar.

![Parsers](docs/screenshots/parsers.png)

**Learn Rust.** An exercise: rustc compiles your file together with the tests.

![Learn Rust](docs/screenshots/rust.png)

**Learn Shell.** Every shell block runs in a temporary folder with the course's sample files.

![Learn Shell](docs/screenshots/shell.png)

## Requirements

- macOS 26 or later, Apple silicon
- Swift 6.2 (Xcode 26 or the matching command line tools)
- Per course, checked when you open it, with the install command on screen:
  - Learn SQL: PostgreSQL 18 from Homebrew (`brew install postgresql@18`)
  - Learn Rust: `rustc` and `cargo` ([rustup](https://rustup.rs))
  - Learn Go: Go 1.25 or later (`brew install go`)
  - Build Your TCP, Parsers and Learn Shell use what ships with macOS

The app starts without any of them; only the course that needs one asks for it.

## Build and run

```bash
./build.sh run
```

That builds a release `build/Learn Things.app` and opens it. Useful arguments, for checking a
screen without clicking through:

```bash
./build.sh run -route library
./build.sh run -route rust/chapter:ownership -appearance light
./build.sh run -route sql/exercise:estoque-baixo -test solution
./build.sh run -lang pt -window 1100x680
```

`-route` takes a course (`tcp`, `sql`, `parsers`, `rust`, `go`, `shell`) and, after a slash,
that course's own route. `-test` runs an exercise with its solution or starter code without
touching your progress.

## Tests

```bash
swift test
```

About five minutes, most of it the SQL course starting its own PostgreSQL and the Rust, Go and
Shell courses compiling every reference solution and wrong answer.

## Progress

Progress lives in `~/Library/Application Support/LearnThings/<course>/`, one file per language.
The first time Learn Things opens, it copies the progress of the old standalone apps, if there
is any. It copies and never moves: the old apps keep working with what they had.

## Layout

```
Sources/
  LearnCore/    languages, courses, resources, progress import, shared content types
  LearnUI/      the course contract, the course picker, shared menus, colors, text scale
  LearnThings/  the app: window, All Courses, menus, language
  <X>Core/      each course's engine, without UI (TCPCore, SQLCore, ParsersCore)
  <X>UI/        each course's screens (TCPUI, SQLUI, ParsersUI)
  CodeCore/     the programming courses' shared model and process runner; each language is an engine
  RustCore/, GoCore/, ShellCore/   what is each language's own: format, examples, errors, toolchain, runner
  CodeUI/       the programming courses' shared screens, editor and theme
  RustUI/, GoUI/, ShellUI/   each course's texts (a CourseSpec) and its Playground
Resources/<course>/   course content, in en/ and pt/
tools/<course>/       content tooling (translation checks, generators)
docs/gotchas/         what each course learned when it was a separate app
```

## License

MIT. See [LICENSE](LICENSE).
