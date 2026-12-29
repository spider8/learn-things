import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct InteriorFigureTests {
    /// Todas as ordens de até três pedidos: o contador da figura responde como o `RefCell` de verdade.
    @Test func theCounterAnswersLikeRefCell() async throws {
        enum Move: CaseIterable { case read, write, drop }
        var program = "#![allow(unused)]\nuse std::cell::RefCell;\n\nfn main() {\n"
        var expected: [String] = []
        for first in Move.allCases { for second in Move.allCases { for third in Move.allCases {
            var cell = BorrowFlag(tries: true)
            var asked: [(name: String, ok: Bool)] = []
            for move in [first, second, third] {
                switch move {
                case .read, .write:
                    let before = cell.guards.count
                    cell.borrow(move == .read ? .shared : .exclusive)
                    let name = cell.lines.last!.split(separator: " ")[1]
                    asked.append((String(name), cell.guards.count > before))
                case .drop:
                    if let guardian = cell.guards.first { cell.release(guardian) }
                }
            }
            // As respostas são lidas no fim, sem soltar nada antes da hora.
            let answers = asked.map { "println!(\"{}\", \($0.name)_ok);" }
            let lines = cell.lines.map { line -> String in
                guard line.contains("borrow") else { return line }
                let name = line.split(separator: " ")[1]
                return line + " let \(name)_ok = \(name).is_ok();"
            }
            program += "{\n" + (lines + ["println!(\"livre {}\", c.try_borrow_mut().is_ok());"] + answers).joined(separator: "\n") + "\n}\n"
            expected += ["livre \(cell.count == 0)"] + asked.map { "\($0.ok)" }
        } } }
        #expect(try await RustProbe.lines(program + "}") == expected)
    }

    @Test func thePanicMessagesAndTheSizeAreReal() async throws {
        let printed = try await RustProbe.lines("""
        use std::cell::{Cell, RefCell};

        fn main() {
            let c = RefCell::new(5);
            let r = c.borrow();
            let refused = c.try_borrow_mut().err().unwrap();
            println!("{refused} {refused:?}");
            drop(r);
            let w = c.borrow_mut();
            let refused = c.try_borrow().err().unwrap();
            println!("{refused} {refused:?}");
            drop(w);
            println!("{} {}", size_of::<RefCell<i32>>(), size_of::<Cell<i32>>());
        }
        """)
        #expect(printed == ["\(BorrowFlag.message(.exclusive)) \(BorrowFlag.error(.exclusive))",
                            "\(BorrowFlag.message(.shared)) \(BorrowFlag.error(.shared))", "\(BorrowFlag.bytes) 4"])
    }
}
