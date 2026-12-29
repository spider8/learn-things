import LearnCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct AsyncFigureTests {
    @Test(arguments: AppLanguage.allCases)
    func parkedCallPrintsWhatTheStepsShow(_ lang: AppLanguage) async throws {
        let call = ParkedCall(lang)
        let printed = try await RustProbe.lines(ParkedCall.preamble(lang) + "\n\n" + call.program)
        #expect(printed == call.steps.last?.output)
        // Cada passo só acrescenta à saída, e a linha acesa existe.
        let count = call.program.components(separatedBy: "\n").count
        for (step, next) in zip(call.steps, call.steps.dropFirst()) { #expect(next.output.starts(with: step.output)) }
        #expect(call.steps.allSatisfy { (1...count).contains($0.line) })
        // O capítulo mostra o mesmo programa.
        let chapter = try #require(courses[lang]?.chapter(id: "async-tokio"))
        #expect(chapter.text.contains(ParkedCall.preamble(lang) + "\n\n" + call.program + "\n```"))
    }

    @Test func futureSizesAreTheCompilers() async throws {
        let call = ParkedCall(.pt)
        let bodies = FutureSize.allCases.map { kind in kind.code(.pt).replacingOccurrences(of: "tarefa", with: "tarefa_\(kind.rawValue)") }
        let sizes = FutureSize.allCases.map { "println!(\"{}\", size_of_val(&tarefa_\($0.rawValue)(3)));" }
        let double = call.program.components(separatedBy: "\n").prefix(6).joined(separator: "\n")
        let printed = try await RustProbe.lines("#![allow(unused)]\n" + ([ParkedCall.preamble(.pt), double] + bodies).joined(separator: "\n\n")
            + "\n\nfn main() {\n println!(\"{}\", size_of_val(&dobrar(3)));\n" + sizes.joined(separator: "\n") + "\n}")
        #expect(printed == ([ParkedCall.bytes] + FutureSize.allCases.map(\.bytes)).map(String.init))
    }

    /// Um executor que dorme até o `Waker`, com um relógio de mentira que pula para a próxima hora
    /// marcada, faz as mesmas consultas da figura.
    @Test func theWokenExecutorPollsTwicePerTask() async throws {
        let printed = try await RustProbe.lines(Self.clock + """

        struct Task { id: usize }
        impl Wake for Task { fn wake(self: Arc<Self>) { QUEUE.lock().unwrap().push_back(self.id); } }

        async fn named(name: &'static str, ms: u64) { Logged(name, wait(ms)).await }

        struct Logged<F>(&'static str, F);
        impl<F: Future + Unpin> Future for Logged<F> {
            type Output = F::Output;
            fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<F::Output> {
                let answer = Pin::new(&mut self.1).poll(cx);
                println!("{} poll({}) {}", now(), self.0, if answer.is_ready() { "Ready" } else { "Pending" });
                answer
            }
        }

        fn main() {
            let mut tasks: Vec<Pin<Box<dyn Future<Output = ()>>>> = vec![Box::pin(named("A", 120)), Box::pin(named("B", 80))];
            QUEUE.lock().unwrap().extend([0, 1]);
            let mut left = tasks.len();
            while left > 0 {
                let next = QUEUE.lock().unwrap().pop_front();
                let Some(id) = next else { advance(); continue };
                let waker = Waker::from(Arc::new(Task { id }));
                if tasks[id].as_mut().poll(&mut Context::from_waker(&waker)).is_ready() { left -= 1; }
            }
        }
        """)
        #expect(printed == WakerRun(.woken, .pt).polls)
        #expect(WakerRun(.woken, .en).polls == WakerRun(.woken, .pt).polls)
    }

    @Test func waitingTogetherTakesTheLongestTime() async throws {
        // `spawn` é uma tarefa que o executor consulta sozinho: aqui, um futuro a mais na mesma rodada.
        let program = Self.clock + """

        fn run(mut tasks: Vec<Pin<Box<dyn Future<Output = ()>>>>) -> u64 {
            *CLOCK.lock().unwrap() = 0;
            let mut cx = Context::from_waker(Waker::noop());
            loop {
                tasks.retain_mut(|t| t.as_mut().poll(&mut cx).is_pending());
                if tasks.is_empty() { return now(); }
                advance();
            }
        }

        struct Join<A, B>(A, B, bool, bool);
        impl<A: Future<Output = ()> + Unpin, B: Future<Output = ()> + Unpin> Future for Join<A, B> {
            type Output = ();
            fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<()> {
                if !self.2 { self.2 = Pin::new(&mut self.0).poll(cx).is_ready(); }
                if !self.3 { self.3 = Pin::new(&mut self.1).poll(cx).is_ready(); }
                if self.2 && self.3 { Poll::Ready(()) } else { Poll::Pending }
            }
        }

        fn main() {
            for (a, b) in [(120, 80), (40, 200), (100, 100)] {
                let sequence = run(vec![Box::pin(async move { wait(a).await; wait(b).await; })]);
                let created = run(vec![Box::pin(async move { let (x, y) = (wait(a), wait(b)); x.await; y.await; })]);
                let join = run(vec![Box::pin(Join(wait(a), wait(b), false, false))]);
                let spawn = run(vec![Box::pin(wait(a)), Box::pin(wait(b))]);
                println!("{sequence} {created} {join} {spawn}");
            }
        }
        """
        let expected = [(120, 80), (40, 200), (100, 100)].map { a, b in
            JoinPlan.Mode.allCases.map { "\(JoinPlan(mode: $0, a: a, b: b).total)" }.joined(separator: " ")
        }
        #expect(try await RustProbe.lines(program) == expected)
    }

    private static let clock = """
    #![allow(unused)]
    use std::collections::{BTreeMap, VecDeque};
    use std::future::Future;
    use std::pin::Pin;
    use std::sync::{Arc, Mutex};
    use std::task::{Context, Poll, Wake, Waker};

    static CLOCK: Mutex<u64> = Mutex::new(0);
    static ALARMS: Mutex<BTreeMap<u64, Vec<Waker>>> = Mutex::new(BTreeMap::new());
    static QUEUE: Mutex<VecDeque<usize>> = Mutex::new(VecDeque::new());

    fn now() -> u64 { *CLOCK.lock().unwrap() }
    fn advance() {
        let (at, wakers) = ALARMS.lock().unwrap().pop_first().expect("ninguém vai acordar");
        *CLOCK.lock().unwrap() = at;
        for waker in wakers { waker.wake(); }
    }

    struct Wait { ms: u64, until: Option<u64> }
    fn wait(ms: u64) -> Wait { Wait { ms, until: None } }
    impl Future for Wait {
        type Output = ();
        fn poll(mut self: Pin<&mut Self>, cx: &mut Context<'_>) -> Poll<()> {
            let until = match self.until {
                Some(until) => until,
                None => {
                    let until = now() + self.ms;
                    ALARMS.lock().unwrap().entry(until).or_default().push(cx.waker().clone());
                    self.until = Some(until);
                    until
                }
            };
            if now() >= until { Poll::Ready(()) } else { Poll::Pending }
        }
    }

    """
}
