// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "LearnThings",
    // macOS 26 e não menos: o SwiftPM grava a versão mínima como versão do SDK no executável, e
    // com uma versão menor o AppKit roda o app em modo de compatibilidade, sem Liquid Glass.
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "LearnCore"),
        // A mecânica das peças em TypeScript: o aluno escreve uma peça, o JavaScriptCore roda os
        // testes com ela e, à sombra, com a de referência. O TCP, o banco de dados e o editor a usam.
        .target(name: "PieceCore", dependencies: ["LearnCore"]),
        .target(name: "TCPCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "DatabaseCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "EditorCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "ProjectionCore", dependencies: ["PieceCore", "LearnCore"]),
        .target(name: "ProjectionUI", dependencies: ["ProjectionCore", "PieceCore", "PieceUI", "LearnUI"]),
        .testTarget(name: "ProjectionCoreTests", dependencies: ["ProjectionCore", "ProjectionUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        .target(name: "BrowserCore", dependencies: ["PieceCore", "LearnCore"]),
        // A libpq do PostgreSQL do Homebrew é aberta com dlopen pelo próprio SQLCore (LibPQ.swift):
        // o app compila e abre sem o PostgreSQL, e o que for instalado com o app aberto já serve.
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

        // Os casos do modo vim são lidos do disco: veja tools/vim/cases.py.
        // Sem testes: a janela em que os dos outros alvos montam as telas.
        .target(name: "TestWindows", path: "Tests/TestWindows"),
        .testTarget(name: "LearnCoreTests", dependencies: ["LearnCore"], exclude: ["VimCases.json"]),
        .testTarget(name: "LearnUITests", dependencies: ["LearnUI", "TestWindows"]),
        .testTarget(name: "CodeCoreTests", dependencies: ["CodeCore"]),
        .testTarget(name: "PieceCoreTests", dependencies: ["PieceCore", "LearnCore"]),
        .testTarget(name: "TCPCoreTests", dependencies: ["TCPCore", "TCPUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"]),
        // As respostas erradas ficam num JSON que o tools/database/wrong.mjs também lê.
        .testTarget(name: "DatabaseCoreTests", dependencies: ["DatabaseCore", "DatabaseUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        // As respostas erradas ficam num JSON que o tools/editor/wrong.mjs também lê.
        .testTarget(name: "EditorCoreTests", dependencies: ["EditorCore", "EditorUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        .testTarget(name: "BrowserCoreTests", dependencies: ["BrowserCore", "BrowserUI", "PieceCore", "PieceUI", "LearnCore", "LearnUI"], exclude: ["WrongAnswers.json"]),
        .testTarget(name: "SQLCoreTests", dependencies: ["SQLCore", "SQLUI", "LearnCore", "LearnUI", "TestWindows"]),
        .testTarget(name: "ParsersCoreTests", dependencies: ["ParsersCore", "LearnCore"]),
        // As respostas erradas são lidas do disco pelos testes, não compiladas.
        .testTarget(name: "RustCoreTests", dependencies: ["RustCore", "RustUI", "CodeCore", "CodeUI", "LearnCore", "LearnUI"], exclude: ["RightAnswers", "WrongAnswers"]),
        .testTarget(name: "GoCoreTests", dependencies: ["GoCore", "CodeCore", "LearnCore"], exclude: ["WrongAnswers"]),
        .testTarget(name: "ShellCoreTests", dependencies: ["ShellCore", "ShellUI", "CodeCore", "LearnCore", "LearnUI"], exclude: ["WrongAnswers"]),
        // Paridade entre os idiomas, sobras e conteúdo: uma vez só, nos três cursos de programação.
        .testTarget(name: "CodeCoursesTests", dependencies: ["RustCore", "GoCore", "ShellCore", "CodeCore", "LearnCore"]),
        // As figuras dos cursos de peças e de programação: cada uma citada uma vez por idioma, e nenhum diagrama digitado.
        .testTarget(name: "FigureTests", dependencies: ["LearnCore", "LearnUI", "PieceUI", "TCPUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "RustUI", "GoUI", "ShellUI", "CodeUI", "CodeCore", "RustCore", "GoCore", "ShellCore", "TestWindows"]),
        // As telas que cada curso declara abrem pela rota.
        .testTarget(name: "CoursePlacesTests", dependencies: ["LearnCore", "ParsersCore", "PieceCore", "PieceUI", "LearnUI", "CodeUI", "RustUI", "GoUI", "ShellUI", "TCPUI", "SQLUI", "ParsersUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "CodeCore", "GoCore", "ShellCore", "SQLCore", "TestWindows"]),
        // Um processo só para ela: ouvir as figuras gira o laço de eventos, e as outras telas terminavam sem dizer nada.
        .testTarget(name: "SpokenFigureTests", dependencies: ["LearnCore", "ParsersCore", "PieceCore", "PieceUI", "LearnUI", "CodeUI", "RustUI", "GoUI", "ShellUI", "TCPUI", "SQLUI", "ParsersUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "CodeCore", "GoCore", "ShellCore", "SQLCore", "RustCore"]),
        // As telas inteiras em cada tamanho de texto, um processo por curso: a queda de um é a falha dele.
        .testTarget(name: "AppTests", dependencies: ["LearnThings", "LearnCore"]),
        .testTarget(name: "ScreenTests", dependencies: ["LearnCore", "LearnUI", "RustUI", "GoUI", "ShellUI", "TCPUI", "SQLUI", "ParsersUI", "DatabaseUI", "EditorUI", "BrowserUI", "ProjectionUI", "TestWindows"]),
    ]
)
