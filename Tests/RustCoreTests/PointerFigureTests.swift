import LearnCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct PointerFigureTests {
    @Test(arguments: AppLanguage.allCases) func theCountsAreThoseOfRc(_ lang: AppLanguage) async throws {
        let run = RcCounts(lang), n = run.names
        // Depois de cada linha acesa, as contagens lidas por alguém que ainda existe.
        let probe: (RcCounts.Step) -> String = { step in
            let owner = step.handles.first { !$0.isWeak }?.name
            return owner.map { "eprintln!(\"{} {}\", Rc::strong_count(&\($0)), Rc::weak_count(&\($0)));" }
                ?? "eprintln!(\"{} 1\", \(n.weak).strong_count());"
        }
        let lines = run.program.components(separatedBy: "\n").enumerated().map { index, line in
            line + (run.steps.first { $0.line == index + 1 }.map(probe) ?? "")
        }
        let process = try await RustProbe.process("""
        #![allow(unused)]
        use std::rc::Rc;
        struct Playlist;
        impl Drop for Playlist { fn drop(&mut self) { println!("\(lang.t("dropped", "descartada"))"); } }
        fn main() { \(lines.joined(separator: "\n")) }
        """)
        #expect(process.stdout.split(separator: "\n").map(String.init) == run.steps.last!.output)
        #expect(process.stderr.split(separator: "\n").map(String.init) == run.steps.map { "\($0.strong) \($0.weak)" })
    }

    @Test(arguments: RcCycle.Back.allCases) func theCycleLeaksOnlyWithRc(_ back: RcCycle.Back) async throws {
        let steps = RcCycle(back, .pt).steps
        let printed = try await RustProbe.lines("""
        #![allow(unused)]
        use std::cell::RefCell;
        use std::rc::{Rc, Weak};

        enum Back { None, Strong(Rc<Node>), Weak(Weak<Node>) }
        struct Node { name: &'static str, back: RefCell<Back>, children: RefCell<Vec<Rc<Node>>> }
        impl Drop for Node { fn drop(&mut self) { println!("drop {}", self.name); } }

        fn node(name: &'static str) -> Rc<Node> { Rc::new(Node { name, back: RefCell::new(Back::None), children: RefCell::default() }) }
        fn show(p: &Weak<Node>, f: &Weak<Node>) {
            // Os dois vínculos do próprio teste não entram na conta.
            println!("{} {} {} {}", p.strong_count(), p.weak_count().saturating_sub(1), f.strong_count(), f.weak_count().saturating_sub(1));
        }

        fn main() {
            let pai = node("pai");
            let filho = node("filho");
            let (p, f) = (Rc::downgrade(&pai), Rc::downgrade(&filho));
            show(&p, &f);
            pai.children.borrow_mut().push(Rc::clone(&filho));
            show(&p, &f);
            *filho.back.borrow_mut() = \(back == .strong ? "Back::Strong(Rc::clone(&pai))" : "Back::Weak(Rc::downgrade(&pai))");
            show(&p, &f);
            drop(filho);
            show(&p, &f);
            drop(pai);
            show(&p, &f);
        }
        """)
        let states = steps.prefix(4).map { "\($0.parent.strong) \($0.parent.weak) \($0.child.strong) \($0.child.weak)" }
        let last = steps.last!
        #expect(printed == states + last.output + ["\(last.parent.strong) 0 \(last.child.strong) 0"])
    }
}
