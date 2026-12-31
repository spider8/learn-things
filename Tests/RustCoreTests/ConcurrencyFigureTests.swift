import LearnCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct ConcurrencyFigureTests {
    /// Two real threads, with separate `load` and `store`, stepping in each of the 20 orders.
    @Test func everyOrderOfTheStepsEndsWithTheFiguresNumber() async throws {
        let orders = SharedCount.everyOrder()
        #expect(orders.count == 20 && orders.count { $0.result == 2 } == 2)
        let schedules = orders.map { "\"" + $0.order.map(\.rawValue).joined() + "\"" }.joined(separator: ", ")
        let printed = try await RustProbe.lines("""
        use std::sync::atomic::{AtomicU32, Ordering::SeqCst};
        use std::sync::mpsc::{Receiver, Sender, channel};
        use std::thread;

        fn worker(n: &AtomicU32, turn: Receiver<()>, done: Sender<()>) {
            turn.recv().unwrap();
            let mut copy = n.load(SeqCst);
            done.send(()).unwrap();
            turn.recv().unwrap();
            copy += 1;
            done.send(()).unwrap();
            turn.recv().unwrap();
            n.store(copy, SeqCst);
            done.send(()).unwrap();
        }

        fn main() {
            for schedule in [\(schedules)] {
                let n = AtomicU32::new(0);
                thread::scope(|s| {
                    let (a, turn_a) = channel();
                    let (b, turn_b) = channel();
                    let (done, step) = channel();
                    let done_b = done.clone();
                    let n = &n;
                    s.spawn(move || worker(n, turn_a, done));
                    s.spawn(move || worker(n, turn_b, done_b));
                    for who in schedule.chars() {
                        if who == 'A' { a.send(()).unwrap() } else { b.send(()).unwrap() }
                        step.recv().unwrap();
                    }
                });
                println!("{}", n.into_inner());
            }
        }
        """)
        #expect(printed == orders.map { "\($0.result)" })
    }

    /// With the lock, any way of pressing the buttons finishes, and at 2.
    @Test func withTheLockEveryOrderGivesTwo() {
        var endings = 0
        func go(_ count: SharedCount) {
            if count.isOver { #expect(count.memory == 2); endings += 1; return }
            let able = SharedCount.Who.allCases.filter(count.canStep)
            #expect(!able.isEmpty)
            for who in able {
                var next = count
                next.step(who)
                go(next)
            }
        }
        go(SharedCount(locked: true))
        #expect(endings > 2)
    }

    @Test(arguments: [true, false]) func theChannelClosesOnlyWithoutSenders(_ drops: Bool) async throws {
        let run = ChannelRun(dropsOriginal: drops, .pt)
        let received = run.steps.last!.received
        let printed = try await RustProbe.lines("""
        use std::sync::mpsc;
        use std::thread;
        use std::time::Duration;

        fn main() {
            let (tx, rx) = mpsc::channel();
            for id in [\(ChannelRun.arrivals.map(String.init).joined(separator: ", "))] {
                let tx = tx.clone();
                thread::spawn(move || tx.send(id * 10).unwrap()).join().unwrap();
            }
            \(drops ? "drop(tx);" : "")
            for _ in 0..3 { println!("{}", rx.recv().unwrap()); }
            println!("{:?}", rx.recv_timeout(Duration::from_millis(20)).unwrap_err());
        }
        """)
        #expect(printed == received.map(String.init) + [run.end == .closed ? "Disconnected" : "Timeout"])
        #expect(run.steps.last!.senders.isEmpty == drops)
        #expect(run.steps.allSatisfy { $0.queue.count <= 2 }, "a fila desenhada tem dois lugares")
    }

    /// At each step, a waiting thread would find the lock taken, and the others are as the drawing says.
    @Test(arguments: [true, false]) func theLocksAreTakenAsDrawn(_ same: Bool) async throws {
        let steps = TwoLocks(sameOrder: same, .pt).steps
        var program = "use std::sync::Mutex;\nfn main() {\n"
        var expected: [String] = []
        for step in steps {
            let held = step.held.keys.map(\.rawValue).sorted()
            program += "{ let x = Mutex::new(()); let y = Mutex::new(());\n"
            for lock in held { program += "let _\(lock.lowercased()) = \(lock.lowercased()).lock().unwrap();\n" }
            program += "println!(\"{} {}\", x.try_lock().is_err(), y.try_lock().is_err()); }\n"
            expected.append("\(held.contains("X")) \(held.contains("Y"))")
            for (thread, lock) in step.wants { #expect(step.held[lock] != nil && step.held[lock] != thread) }
        }
        #expect(try await RustProbe.lines(program + "}") == expected)
        #expect(steps.contains(where: \.stuck) == !same)
        #expect(steps.last!.stuck == !same)
    }
}
