// swift-tools-version: 6.2
import PackageDescription

/// O libpq vem do postgresql@18 do Homebrew, o mesmo que o curso de SQL usa como servidor. É
/// ligado de forma fraca: sem o PostgreSQL instalado o app abre do mesmo jeito, e só o curso de
/// SQL pede a instalação.
let libpq = "/opt/homebrew/opt/postgresql@18/lib/postgresql"

let package = Package(
    name: "LearnThings",
    // macOS 26 e não menos: o SwiftPM grava a versão mínima como versão do SDK no executável, e
    // com uma versão menor o AppKit roda o app em modo de compatibilidade, sem Liquid Glass.
    platforms: [.macOS(.v26)],
    targets: [
        .target(name: "LearnCore"),
        .target(name: "TCPCore", dependencies: ["LearnCore"]),
        .systemLibrary(name: "CLibPQ", path: "Sources/CLibPQ"),
        .target(
            name: "SQLCore",
            dependencies: ["LearnCore", "CLibPQ"],
            linkerSettings: [.unsafeFlags(["-L\(libpq)", "-Xlinker", "-weak-lpq", "-Xlinker", "-rpath", "-Xlinker", libpq])]
        ),
        .target(name: "ParsersCore", dependencies: ["LearnCore"]),
        .target(name: "RustCore", dependencies: ["LearnCore"]),
        .target(name: "GoCore", dependencies: ["LearnCore"]),
        .target(name: "ShellCore", dependencies: ["LearnCore"]),

        .target(name: "LearnUI", dependencies: ["LearnCore"]),
        .target(name: "RustUI", dependencies: ["RustCore", "LearnUI"]),
        .target(name: "GoUI", dependencies: ["GoCore", "LearnUI"]),
        .target(name: "ShellUI", dependencies: ["ShellCore", "LearnUI"]),
        .target(name: "TCPUI", dependencies: ["TCPCore", "LearnUI"]),
        .target(name: "SQLUI", dependencies: ["SQLCore", "LearnUI"]),
        .target(name: "ParsersUI", dependencies: ["ParsersCore", "LearnUI"]),
        .executableTarget(name: "LearnThings", dependencies: ["LearnUI", "TCPUI", "SQLUI", "ParsersUI", "RustUI", "GoUI", "ShellUI"]),

        .testTarget(name: "LearnCoreTests", dependencies: ["LearnCore"]),
        .testTarget(name: "TCPCoreTests", dependencies: ["TCPCore", "LearnCore"]),
        .testTarget(name: "SQLCoreTests", dependencies: ["SQLCore", "LearnCore"]),
        .testTarget(name: "ParsersCoreTests", dependencies: ["ParsersCore", "LearnCore"]),
        // As respostas erradas são lidas do disco pelos testes, não compiladas.
        .testTarget(name: "RustCoreTests", dependencies: ["RustCore", "LearnCore"], exclude: ["WrongAnswers"]),
        .testTarget(name: "GoCoreTests", dependencies: ["GoCore", "LearnCore"], exclude: ["WrongAnswers"]),
        .testTarget(name: "ShellCoreTests", dependencies: ["ShellCore", "LearnCore"], exclude: ["WrongAnswers"]),
    ]
)
