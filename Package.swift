// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LearnThings",
    // macOS 26 and no lower: SwiftPM writes the minimum version as the executable's SDK version,
    // and with a lower one AppKit runs the app in compatibility mode, without Liquid Glass.
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "LearnCore"),
        // The mechanics of the TypeScript pieces: the learner writes a piece, JavaScriptCore runs
        // the tests against it and, in the shadow, against the reference one. The piece courses use
        // it.
        .target(name: "PieceCore", dependencies: ["LearnCore"]),
        .target(name: "TCPCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "DatabaseCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "EditorCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "ProjectionCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "ProjectionUI", dependencies: ["ProjectionCore", "PieceCore", "PieceUI", "LearnUI"]),
        .testTarget(name: "ProjectionCoreTests", dependencies: ["ProjectionCore", "ProjectionUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        .target(name: "BrowserCore", dependencies: ["PieceCore", "LearnCore"]),
        // SQLCore itself opens Homebrew PostgreSQL's libpq with dlopen (LibPQ.swift): the app
        // compiles and opens without PostgreSQL, and one installed while the app is open already
        // works.
        .target(name: "SQLCore", dependencies: ["LearnCore"]),
        .target(name: "ParsersCore", dependencies: ["LearnCore"]),
        .target(name: "CodeCore", dependencies: ["LearnCore"]),
        .target(name: "RustCore", dependencies: ["CodeCore", "LearnCore"]),
        .target(name: "GoCore", dependencies: ["CodeCore", "LearnCore"]),
        .target(name: "ShellCore", dependencies: ["CodeCore", "LearnCore"]),

        .target(name: "LearnUI", dependencies: ["LearnCore"]),
        .target(name: "CodeUI", dependencies: ["CodeCore", "LearnUI"]),
        .target(name: "RustUI", dependencies: ["RustCore", "CodeCore", "CodeUI", "LearnUI"]),
        .target(name: "GoUI", dependencies: ["GoCore", "CodeCore", "CodeUI", "LearnUI"]),
        .target(name: "ShellUI", dependencies: ["ShellCore", "CodeCore", "CodeUI", "LearnUI"]),
        .target(name: "PieceUI", dependencies: ["PieceCore", "LearnUI"]),
        .target(name: "TCPUI", dependencies: ["TCPCore", "PieceCore", "PieceUI", "LearnUI"]),
        .target(name: "DatabaseUI", dependencies: ["DatabaseCore", "PieceCore", "PieceUI", "LearnUI"]),
        .target(name: "EditorUI", dependencies: ["EditorCore", "PieceCore", "PieceUI", "LearnUI"]),
        .target(name: "BrowserUI", dependencies: ["BrowserCore", "PieceCore", "PieceUI", "LearnUI"]),
        .target(name: "SQLUI", dependencies: ["SQLCore", "LearnUI"]),
        .target(name: "ParsersUI", dependencies: ["ParsersCore", "LearnUI"]),
        .executableTarget(name: "LearnThings", dependencies: ["LearnUI", "TCPUI", "SQLUI", "ParsersUI", "RustUI", "GoUI", "ShellUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI"]),

        // The vim mode cases are read from disk: see tools/vim/cases.py.
        // No tests: the window where those of the other targets mount the screens.
        .target(name: "TestWindows", path: "Tests/TestWindows"),
        .testTarget(name: "LearnCoreTests", dependencies: ["LearnCore"], exclude: ["VimCases.json"]),
        .testTarget(name: "LearnUITests", dependencies: ["LearnUI", "TestWindows"]),
        .testTarget(name: "CodeCoreTests", dependencies: ["CodeCore"]),
        .testTarget(name: "PieceCoreTests", dependencies: ["PieceCore", "LearnCore"]),
        .testTarget(name: "TCPCoreTests", dependencies: ["TCPCore", "TCPUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"]),
        // The wrong answers live in a JSON file that tools/database/wrong.mjs also reads.
        .testTarget(name: "DatabaseCoreTests", dependencies: ["DatabaseCore", "DatabaseUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        // The wrong answers live in a JSON file that tools/editor/wrong.mjs also reads.
        .testTarget(name: "EditorCoreTests", dependencies: ["EditorCore", "EditorUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        .testTarget(name: "BrowserCoreTests", dependencies: ["BrowserCore", "BrowserUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        .testTarget(name: "SQLCoreTests", dependencies: ["SQLCore", "SQLUI", "LearnCore", "LearnUI", "TestWindows"]),
        .testTarget(name: "ParsersCoreTests", dependencies: ["ParsersCore", "LearnCore"]),
        // The tests read the wrong answers from disk; they are not compiled.
        .testTarget(name: "RustCoreTests", dependencies: ["RustCore", "RustUI", "CodeCore", "CodeUI", "LearnCore", "LearnUI"], exclude: ["RightAnswers", "WrongAnswers"]),
        .testTarget(name: "GoCoreTests", dependencies: ["GoCore", "CodeCore", "LearnCore"], exclude: ["WrongAnswers"]),
        .testTarget(name: "ShellCoreTests", dependencies: ["ShellCore", "ShellUI", "CodeCore", "LearnCore", "LearnUI"], exclude: ["WrongAnswers"]),
        // Parity between languages, leftovers and content: only once, across the three programming courses.
        .testTarget(name: "CodeCoursesTests", dependencies: ["RustCore", "GoCore", "ShellCore", "CodeCore", "LearnCore"]),
        // The figures of the piece courses and the programming courses: each one cited once per
        // language, and no hand-typed diagrams.
        .testTarget(name: "FigureTests", dependencies: ["LearnCore", "LearnUI", "PieceUI", "TCPUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "RustUI", "GoUI", "ShellUI", "CodeUI", "CodeCore", "RustCore", "GoCore", "ShellCore", "TestWindows"]),
        // The screens each course declares open through the route.
        .testTarget(name: "CoursePlacesTests", dependencies: ["LearnCore", "ParsersCore", "PieceCore", "PieceUI", "LearnUI", "CodeUI", "RustUI", "GoUI", "ShellUI", "TCPUI", "SQLUI", "ParsersUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "CodeCore", "GoCore", "ShellCore", "SQLCore", "TestWindows"]),
        // A process of its own: listening to the figures spins the event loop, and the other
        // screens ended without saying anything.
        .testTarget(name: "SpokenFigureTests", dependencies: ["LearnCore", "ParsersCore", "PieceCore", "PieceUI", "LearnUI", "CodeUI", "RustUI", "GoUI", "ShellUI", "TCPUI", "SQLUI", "ParsersUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "CodeCore", "GoCore", "ShellCore", "SQLCore", "RustCore"]),
        // The whole screens at each text size, one process per course: a crash in one is its own failure.
        .testTarget(name: "AppTests", dependencies: ["LearnThings", "LearnCore", "LearnUI", "TestWindows"]),
        .testTarget(name: "ScreenTests", dependencies: ["LearnCore", "LearnUI", "RustUI", "GoUI", "ShellUI", "TCPUI", "SQLUI", "ParsersUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "TestWindows"]),
    ]
)
