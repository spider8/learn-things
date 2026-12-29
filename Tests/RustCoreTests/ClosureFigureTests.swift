import LearnCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct ClosureFigureTests {
    @Test(arguments: AppLanguage.allCases) func captureSizesAndTraitsAreTheCompilers(_ lang: AppLanguage) async throws {
        let argument = { (capture: Capture) in capture == .nothing ? "(i32) -> R" : "() -> R" }
        func program(_ capture: Capture, _ call: Capture.Call) -> String {
            """
            #![allow(unused, unused_mut)]
            fn check<R, F: \(call.name)\(argument(capture))>(f: F) -> usize { size_of_val(&f) }
            fn main() {
                let \(lang.t("name", "nome")) = String::from("Ana");
                let mut \(lang.t("clicks", "cliques")) = 0;
                println!("{}", check(\(capture.body(lang))));
            }
            """
        }
        for capture in Capture.allCases {
            #expect(try await RustProbe.lines(program(capture, capture.call)) == ["\(capture.bytes)"])
            if let stricter = Capture.Call(rawValue: capture.call.rawValue - 1) {
                #expect(try await RustProbe.error(program(capture, stricter)).code != nil, "\(capture) não é \(stricter.name)")
            }
        }
    }

    @Test func theChainCallsTheClosuresInTheOrderOfTheFigure() async throws {
        let printed = try await RustProbe.lines("""
        fn even(x: i32) -> bool { println!("filter {x}"); x % 2 == 0 }
        fn times_ten(x: i32) -> i32 { println!("map {x}"); x * 10 }
        fn main() {
            let v = vec![1, 2, 3, 4, 5, 6];
            let r: Vec<i32> = v.iter().filter(|x| even(**x)).map(|x| times_ten(*x)).take(2).collect();
            println!("{r:?}");
            let a: Vec<i32> = v.iter().copied().filter(|x| even(*x)).collect();
            let b: Vec<i32> = a.iter().copied().map(times_ten).collect();
            println!("{:?}", &b[..2]);
        }
        """)
        let runs = PullRun.Mode.allCases.map { PullRun($0, .pt) }
        #expect(printed == runs.flatMap { $0.calls + ["\($0.steps.last!.result)"] })
        for run in runs { #expect(run.calls.count == run.steps.last!.filtered + run.steps.last!.mapped) }
    }
}
