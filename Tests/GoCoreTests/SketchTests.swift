import Foundation
@testable import GoCore
import LearnCore
import Testing

/// What each figure claims, checked with the real `go`. The ones that depend on time run on the
/// fake clock of `testing/synctest`, and always give the same number.
@Suite(.enabled(if: toolchain != nil)) struct Sketches {
    private struct GoFailure: Error { let output: String }

    /// Runs files in a new module and returns the output lines.
    private func go(_ arguments: [String], _ files: [String: String], environment: [String: String] = [:], mayFail: Bool = false) throws -> [String] {
        let folder = FileManager.default.temporaryDirectory.appending(path: "learn-go-sketch-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        for (name, source) in files.merging(["go.mod": "module exercise\n\ngo 1.25\n"], uniquingKeysWith: { own, _ in own }) {
            let file = folder.appending(path: name)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try source.write(to: file, atomically: true, encoding: .utf8)
        }
        let process = Process(), pipe = Pipe()
        process.executableURL = toolchain!.go
        process.arguments = arguments
        process.currentDirectoryURL = folder
        process.environment = toolchain!.environment().merging(environment) { $1 }
        process.standardOutput = pipe
        process.standardError = pipe
        try process.run()
        let output = String(decoding: pipe.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
        process.waitUntilExit()
        if !mayFail, process.terminationStatus != 0 { throw GoFailure(output: output) }
        return output.split(separator: "\n").map(String.init)
    }

    /// The lines a test with the fake clock prints, without those of `go test` itself.
    private func bubble(_ source: String) throws -> [String] {
        try go(["test", "-count=1", "-v", "."], ["figura_test.go": source]).filter { $0.hasPrefix("> ") }.map { String($0.dropFirst(2)) }
    }

    // MARK: Channels

    /// All sequences of six sends, receives and closes, with capacity from 0 to 3.
    @Test func channelsStopAndDeliverLikeGo() throws {
        let real = try bubble("""
        package figura

        import (
        	"fmt"
        	"testing"
        	"testing/synctest"
        )

        func panics(f func()) (did bool) {
        	defer func() { did = recover() != nil }()
        	f()
        	return
        }

        func TestCanal(t *testing.T) {
        	for capacity := range 4 {
        		for n := range 729 {
        			synctest.Test(t, func(t *testing.T) {
        				c := make(chan int, capacity)
        				next, zeros := 1, 0
        				var sending, receiving, closed bool
        				got := []int{}
        				line := ""
        				for k, x := 0, n; k < 6; k, x = k+1, x/3 {
        					bad := false
        					switch x % 3 {
        					case 0:
        						if sending {
        							break
        						}
        						if closed {
        							bad = panics(func() { c <- 0 })
        							break
        						}
        						v := next
        						next++
        						sending = true
        						go func() { c <- v; sending = false }()
        					case 1:
        						if receiving {
        							break
        						}
        						receiving = true
        						go func() {
        							if v, ok := <-c; ok {
        								got = append(got, v)
        							} else {
        								zeros++
        							}
        							receiving = false
        						}()
        					case 2:
        						if closed {
        							bad = panics(func() { close(c) })
        						} else if !sending {
        							close(c)
        							closed = true
        						}
        					}
        					synctest.Wait()
        					line += fmt.Sprint(len(c), sending, receiving, got, zeros, bad, ";")
        				}
        				fmt.Println(">", capacity, n, line)
        				if sending {
        					for range 4 {
        						select {
        						case <-c:
        							synctest.Wait()
        						default:
        						}
        					}
        				} else if !closed {
        					close(c)
        				}
        			})
        		}
        	}
        }
        """)
        var sketched: [String] = []
        for capacity in 0..<4 {
            for n in 0..<729 {
                var channel = ChannelSketch(capacity: capacity), zeros = 0, line = "", x = n
                for _ in 0..<6 {
                    var bad = false
                    switch x % 3 {
                    case 0: channel.send()
                    case 1: channel.receive()
                    default: channel.close()
                    }
                    switch channel.last {
                    case .panicSendOnClosed where x % 3 == 0, .panicCloseOfClosed where x % 3 == 2: bad = true
                    case .drained where x % 3 == 1, .closedWakingReceiver where x % 3 == 2: zeros += 1
                    default: break
                    }
                    line += "\(channel.count) \(channel.waitingSend != nil) \(channel.receiverWaits) [\(channel.received.map(String.init).joined(separator: " "))] \(zeros) \(bad) ;"
                    x /= 3
                }
                sketched.append("\(capacity) \(n) \(line)")
            }
        }
        #expect(real.count == sketched.count)
        let wrong = zip(real, sketched).filter { $0.0.filter { $0 != " " } != $0.1.filter { $0 != " " } }
        #expect(wrong.isEmpty, "\(wrong.count) diferentes; a primeira: \(String(describing: wrong.first))")
    }

    @Test func closingWithASendWaitingPanicsInTheSender() throws {
        var channel = ChannelSketch(capacity: 0)
        channel.send()
        channel.close()
        #expect(channel.last == .panicInWaitingSend)
        let output = try go(["run", "."], ["main.go": """
        package main

        import "time"

        func main() {
        	c := make(chan int)
        	go func() { time.Sleep(20 * time.Millisecond); close(c) }()
        	c <- 1
        }
        """], mayFail: true)
        #expect(output.first == "panic: send on closed channel")
    }

    @Test func selectPicksAnyOfTheReadyOnes() throws {
        let counts = try go(["run", "."], ["main.go": """
        package main

        import "fmt"

        func main() {
        	a, b, c := make(chan int, 1), make(chan int, 1), make(chan int, 1)
        	a <- 1
        	c <- 1
        	var n [3]int
        	for range 3000 {
        		select {
        		case <-a:
        			n[0]++
        			a <- 1
        		case <-b:
        			n[1]++
        		case <-c:
        			n[2]++
        			c <- 1
        		}
        	}
        	fmt.Println(n[0])
        	fmt.Println(n[1])
        	fmt.Println(n[2])
        }
        """]).compactMap(Int.init)
        // Half of 3000, with a margin of ten standard deviations.
        #expect(counts.count == 3 && counts[1] == 0 && abs(counts[0] - 1500) < 280 && abs(counts[2] - 1500) < 280, "\(counts)")
        var random = SystemRandomNumberGenerator()
        #expect(SelectSketch.run(ready: [1], fallback: .default, using: &random) == .channel(1))
        #expect(SelectSketch.run(ready: [], fallback: .default, using: &random) == .fallback)
        #expect(SelectSketch.run(ready: [], fallback: .none, using: &random) == .parked)
    }

    // MARK: Goroutines

    @Test(arguments: [1, 2]) func schedulerKeepsEveryGoroutineInOnePlace(_ slots: Int) {
        for step in SchedulerSketch.steps(slots: slots) {
            let all = step.running.compactMap { $0 } + step.queues.joined() + step.global + step.parked + step.done
            #expect(Set(all).count == all.count && step.running.count == slots && step.queues.count == slots, "\(step.move)")
            #expect(step.move == .start ? all == [0] : Set(all) == Set(SchedulerSketch.goroutines), "\(step.move)")
        }
    }

    /// The queue in the drawing, and the hundred stuck ones, in `go`.
    @Test func queueOrderAndLeaksAreTheRealOnes() throws {
        let output = try go(["run", "."], ["main.go": """
        package main

        import (
        	"fmt"
        	"runtime"
        	"sync"
        	"time"
        )

        func pedido(buffer int) {
        	c := make(chan string, buffer)
        	go func() {
        		time.Sleep(20 * time.Millisecond)
        		c <- "resposta"
        	}()
        	select {
        	case <-c:
        	case <-time.After(time.Millisecond):
        	}
        }

        func vivas(buffer int) int {
        	antes := runtime.NumGoroutine()
        	for range 100 {
        		go pedido(buffer)
        	}
        	time.Sleep(300 * time.Millisecond)
        	return 1 + runtime.NumGoroutine() - antes
        }

        func main() {
        	fmt.Println(vivas(1), vivas(0))
        	runtime.GOMAXPROCS(1)
        	mesmas := 0
        	for range 20 {
        		ordem := []int{}
        		var wg sync.WaitGroup
        		for i := range 6 {
        			wg.Go(func() { ordem = append(ordem, i+1) })
        		}
        		wg.Wait()
        		if fmt.Sprint(ordem) == "[6 1 2 3 4 5]" {
        			mesmas++
        		}
        	}
        	fmt.Println(mesmas > 10)
        	var wg sync.WaitGroup
        	feitas := 0
        	for range 5 {
        		go func() { wg.Add(1); feitas++; wg.Done() }()
        	}
        	wg.Wait()
        	fmt.Println(feitas)
        }
        """])
        #expect(output == ["1 101", "true", "0"])
        #expect(SchedulerSketch.steps(slots: 1)[1].queues == [[6, 1, 2, 3, 4, 5]])
    }

    // MARK: Locks

    @Test func onlyTwoOrdersSaveBothIncrements() {
        let free = IncrementSketch.outcomes(locked: false), locked = IncrementSketch.outcomes(locked: true)
        #expect(free.count == 20 && free.values.filter { $0 == 43 }.count == 2 && free.values.filter { $0 == 42 }.count == 18)
        #expect(locked.count == 2 && locked.values.allSatisfy { $0 == 43 })
    }

    @Test func lockQueuesAddUp() throws {
        // One at a time: five times the time inside, with no gap between them.
        #expect(LockQueueSketch(.mutex, inside: 4).end == 20)
        let shared = LockQueueSketch(.readWrite, inside: 4)
        #expect(shared.rows.map { $0.last!.start } == [0, 1, 5, 9, 9] && shared.end == 13)
        for inside in 1...10 {
            #expect(LockQueueSketch(.readWrite, inside: inside).end <= LockQueueSketch(.mutex, inside: inside).end)
        }
        // The legend comes from what happened in the queue, not from the chosen lock.
        for lock in LockQueueSketch.Lock.allCases {
            for inside in 1...10 {
                let queue = LockQueueSketch(lock, inside: inside)
                let within = queue.rows.map { $0.last! }
                let together = (0..<4).filter { within[$0].end > within[$0 + 1].start }
                switch queue.story {
                case .nobodyMeets: #expect(queue.waited == 0 && together.isEmpty)
                case .oneAtATime: #expect(queue.waited > 0 && together.isEmpty)
                case .readersTogether:
                    #expect(together == [0, 3])
                    #expect(within[2].start == within[1].end && within[3].start == within[2].end && within[4].start == within[2].end)
                }
            }
        }
        #expect(LockQueueSketch(.mutex, inside: 1).rows == LockQueueSketch(.readWrite, inside: 1).rows)
        let output = try go(["run", "."], ["main.go": """
        package main

        import (
        	"fmt"
        	"sync"
        	"time"
        )

        func main() {
        	var mu sync.RWMutex
        	mu.RLock()
        	antes := mu.TryRLock()
        	mu.RUnlock()
        	go mu.Lock()
        	time.Sleep(50 * time.Millisecond)
        	fmt.Println(antes, mu.TryRLock())
        }
        """])
        #expect(output == ["true false"])
    }

    @Test func figureProgramsPrintWhatTheFigureSays() throws {
        for program in FigureProgram.all {
            let printed = try go(["run", "."], ["main.go": GoLanguage.program(program.whole)], mayFail: program.error != nil)
            if let error = program.error {
                #expect(printed.contains { $0.contains(error) }, "\(program.code)\n\(printed)")
            } else {
                #expect(printed == program.output.components(separatedBy: "\n"), "\(program.code)")
            }
        }
    }

    @Test(arguments: FigureProgram.Escape.allCases) func theCompilerDecidesWhereTheVariableLives(_ version: FigureProgram.Escape) throws {
        let report = try go(["build", "-gcflags=-m", "."], ["main.go": GoLanguage.program(version.program.whole)])
        let moved = report.filter { $0.contains("moved to heap") }
        #expect(moved.count == (version.verdict == nil ? 0 : 1), "\(report)")
        if let verdict = version.verdict { #expect(moved[0].hasSuffix(verdict)) }
    }

    @Test(arguments: [WorkerSketch.similar, WorkerSketch.lopsided]) func workersFinishWhenGoSays(_ durations: [Int]) throws {
        let real = try bubble("""
        package figura

        import (
        	"fmt"
        	"sync"
        	"testing"
        	"testing/synctest"
        	"time"
        )

        func TestTrabalhadores(t *testing.T) {
        	for n := 1; n <= 4; n++ {
        		synctest.Test(t, func(t *testing.T) {
        			inicio := time.Now()
        			tarefas := make(chan int)
        			var wg sync.WaitGroup
        			for range n {
        				wg.Go(func() {
        					for d := range tarefas {
        						time.Sleep(time.Duration(d) * 10 * time.Millisecond)
        					}
        				})
        			}
        			for _, d := range []int{\(durations.map(String.init).joined(separator: ", "))} {
        				tarefas <- d
        			}
        			close(tarefas)
        			wg.Wait()
        			fmt.Println(">", time.Since(inicio).Milliseconds()/10)
        		})
        	}
        }
        """)
        #expect(real.compactMap(Int.init) == (1...4).map { WorkerSketch(workers: $0, durations: durations).end })
    }

    // MARK: Contexts

    @Test func contextsStopLikeGo() throws {
        let nodes = ContextSketch.Node.allCases
        let real = try bubble("""
        package figura

        import (
        	"context"
        	"fmt"
        	"testing"
        	"testing/synctest"
        	"time"
        )

        func TestContexto(t *testing.T) {
        	const d = 100 * time.Millisecond
        	for cortado := range 6 {
        		synctest.Test(t, func(t *testing.T) {
        			fundo := context.Background()
        			pedido, c1 := context.WithTimeout(fundo, 20*d)
        			banco, c2 := context.WithTimeout(pedido, 100*d)
        			consulta, c3 := context.WithCancel(banco)
        			cache, c4 := context.WithTimeout(pedido, 5*d)
        			registro, c5 := context.WithCancel(pedido)
        			cancelar := []func(){func() {}, c1, c2, c3, c4, c5}
        			for _, c := range cancelar {
        				defer c()
        			}
        			time.Sleep(d / 2)
        			for agora := range 31 {
        				if agora == 3 {
        					cancelar[cortado]()
        				}
        				synctest.Wait()
        				linha := ""
        				for _, ctx := range []context.Context{fundo, pedido, banco, consulta, cache, registro} {
        					switch ctx.Err() {
        					case nil:
        						linha += "."
        					case context.Canceled:
        						linha += "c"
        					default:
        						linha += "p"
        					}
        				}
        				fmt.Println(">", linha)
        				time.Sleep(d)
        			}
        		})
        	}
        }
        """)
        var sketched: [String] = []
        for cut in nodes {
            var tree = ContextSketch()
            for now in 0...ContextSketch.end {
                if now == 3 { tree.cancel(cut, at: now) }
                sketched.append(nodes.map { node in
                    switch tree.reason(node, at: now) {
                    case nil: "."
                    case .canceled: "c"
                    case .deadline: "p"
                    }
                }.joined())
            }
        }
        #expect(real == sketched)
        #expect(ContextSketch.deadline(.query) == 20 && ContextSketch.deadline(.cache) == 5)
    }

    /// Each legend of the tree only shows up when what it claims is in the drawing: every pair of
    /// cancellations, at every instant.
    @Test func contextStoriesAreTrue() {
        let nodes = ContextSketch.Node.allCases, times = [0, 3, 4, 5, 6, 19, 20, 25]
        var told: Set<ContextSketch.Story> = []
        for first in nodes { for second in nodes { for a in times { for b in times where b >= a {
            var tree = ContextSketch()
            tree.cancel(first, at: a)
            tree.cancel(second, at: b)
            for now in b...ContextSketch.end {
                let story = tree.story(at: now), stopped = { (node: ContextSketch.Node) in tree.reason(node, at: now) }
                told.insert(story)
                let request = stopped(.request)
                switch story {
                case .nothingYet: #expect(nodes.allSatisfy { stopped($0) == nil })
                case .requestDeadline: #expect(request == .deadline && nodes.dropFirst().allSatisfy { stopped($0) != nil })
                case .requestCanceled: #expect(request == .canceled && nodes.dropFirst().allSatisfy { stopped($0) != nil })
                case .cacheDeadline: #expect(request == nil && stopped(.cache) == .deadline)
                case .databaseCanceled(let tookQuery):
                    #expect(request == nil && stopped(.database) == .canceled && stopped(.query) == .canceled)
                    #expect(tookQuery == !(tree.canceledAt[.query] != nil && first == .query), "\(first) \(a) \(second) \(b)")
                case .logTold: #expect(request == nil && stopped(.log) == .canceled && !ContextSketch.listens(.log))
                case .leafCanceled(let node):
                    #expect(request == nil && stopped(node) == .canceled && ContextSketch.listens(node))
                    #expect(!nodes.contains { ContextSketch.parent($0) == node })
                }
            }
        } } } }
        #expect(told == [.nothingYet, .cacheDeadline, .requestDeadline, .requestCanceled, .databaseCanceled(tookQuery: true),
                         .databaseCanceled(tookQuery: false), .logTold, .leafCanceled(.query), .leafCanceled(.cache)])
    }

    // MARK: Maps

    @Test(arguments: AppLanguage.allCases) func mapSketchFindsWhatItStores(_ language: AppLanguage) throws {
        var map = MapSketch(seed: MapSketch.seed(language))
        let stock = MapSketch.stock(language), asked = MapSketch.asked(language)
        var places: [MapSketch.Place?] = [], sizes: [Int] = []
        for item in stock {
            map.insert(item.key, item.value)
            places.append(map.place(of: stock[0].key))
            sizes.append(map.groups.count)
        }
        #expect(sizes == Array(repeating: 1, count: 8) + Array(repeating: 2, count: 6) + [4, 4])
        #expect(Set(places.map { $0?.group }).count == 3, "the first key changes group at every growth")
        for item in stock { #expect(map.search(item.key).value == item.value && map.search(item.key).found != nil, "\(item.key)") }
        for key in asked.prefix(3) { #expect(map.search(key).matches.count == 1, "\(key)") }
        // One absent key has the tag of another key, and the full comparison discards it; the other
        // not even that.
        #expect(map.search(asked[3]).matches.count == 1 && map.search(asked[3]).found == nil)
        #expect(map.search(asked[4]).matches.isEmpty && map.search(asked[4]).found == nil)
        #expect(Set(asked.map { map.search($0).group }).count == 4)
    }

    /// The drawing's limits are the ones in the installed Go's code.
    @Test func mapLimitsAreInTheSource() throws {
        let root = try #require(try go(["env", "GOROOT"], [:]).first)
        let maps = try ["group.go", "table.go", "map.go"].map { try String(contentsOfFile: "\(root)/src/internal/runtime/maps/\($0)", encoding: .utf8) }.joined()
        #expect(maps.contains("maxAvgGroupLoad = 7") && maps.contains("maxTableCapacity = 1024"))
        #expect(maps.contains("return h >> 7") && maps.contains("return h & 0x7f"))
    }

    // MARK: Memory

    /// The real collector takes the same objects as the drawing, with any combination of cuts.
    @Test func collectorTakesTheSameObjects() throws {
        let cuts: [Set<HeapSketch.Cut>] = [[], [.global], [.field], [.global, .field]]
        let output = try go(["run", "."], ["main.go": """
        package main

        import (
        	"fmt"
        	"runtime"
        	"weak"
        )

        type objeto struct {
        	setas []*objeto
        	peso  [64]byte
        }

        var global *objeto

        //go:noinline
        func montar() (*objeto, []weak.Pointer[objeto]) {
        	o := make([]*objeto, \(HeapSketch.names.count))
        	fracos := make([]weak.Pointer[objeto], len(o))
        	for i := range o {
        		o[i] = &objeto{}
        		fracos[i] = weak.Make(o[i])
        	}
        	for _, s := range [][2]int{\(HeapSketch.edges.map { "{\($0.0), \($0.1)}" }.joined(separator: ", "))} {
        		o[s[0]].setas = append(o[s[0]].setas, o[s[1]])
        	}
        	global = o[4]
        	return o[0], fracos
        }

        func main() {
        	for corte := range 4 {
        		pilha, fracos := montar()
        		if corte&1 != 0 {
        			global = nil
        		}
        		if corte&2 != 0 {
        			pilha.setas = pilha.setas[1:]
        			pilha.setas = append([]*objeto(nil), pilha.setas...)
        		}
        		runtime.GC()
        		lixo := []int{}
        		for i, f := range fracos {
        			if f.Value() == nil {
        				lixo = append(lixo, i)
        			}
        		}
        		fmt.Println(lixo)
        		runtime.KeepAlive(pilha)
        	}
        }
        """])
        #expect(output == cuts.map { "[" + HeapSketch(cuts: $0).garbage.map(String.init).joined(separator: " ") + "]" })
    }

    @Test func heapGoalFollowsTheFormula() throws {
        // The example from the official guide: 8 MB live, 1 of stacks and 1 of globals give 18.
        #expect(PaceSketch(live: 8, gogc: 100).target == 18)
        #expect(PaceSketch(live: 8, gogc: 50).target == 13 && PaceSketch(live: 8, gogc: 200).target == 28)
        #expect(PaceSketch(live: 8, gogc: 200, limit: 20).target == 18)
        let output = try go(["run", "."], ["main.go": """
        package main

        import (
        	"fmt"
        	"runtime"
        	"runtime/debug"
        	"runtime/metrics"
        )

        func main() {
        	vivo := make([]*[1 << 20]byte, 64)
        	for i := range vivo {
        		vivo[i] = new([1 << 20]byte)
        	}
        	for _, gogc := range []int{50, 100, 200} {
        		debug.SetGCPercent(gogc)
        		runtime.GC()
        		s := []metrics.Sample{{Name: "/gc/heap/goal:bytes"}, {Name: "/gc/heap/live:bytes"}, {Name: "/gc/scan/stack:bytes"}, {Name: "/gc/scan/globals:bytes"}}
        		metrics.Read(s)
        		v := func(i int) float64 { return float64(s[i].Value.Uint64()) }
        		conta := v(1) + (v(1)+v(2)+v(3))*float64(gogc)/100
        		fmt.Println(v(0)/conta > 0.98 && v(0)/conta < 1.02)
        	}
        	runtime.KeepAlive(vivo)
        }
        """])
        #expect(output == ["true", "true", "true"])
    }

    // MARK: Types

    /// The 45 type and constraint combinations, and the 20 constraint and operation ones, in the compiler.
    @Test func constraintsAdmitWhatTheCompilerAdmits() throws {
        var source = "package figura\n\nimport \"cmp\"\n\ntype Dollars float64\ntype usaCmp interface{ cmp.Ordered }\n\n", names: [Int: String] = [:], refused: Set<String> = []
        func add(_ line: String, _ name: String, _ accepted: Bool) {
            source += line + "\n"
            names[source.split(separator: "\n", omittingEmptySubsequences: false).count - 1] = name
            if !accepted { refused.insert(name) }
        }
        for (index, constraint) in ConstraintSketch.allCases.enumerated() {
            source += "func f\(index)[T \(constraint.rawValue)]() {}\n"
            for (other, sample) in ConstraintSketch.Sample.allCases.enumerated() {
                add("func t\(index)_\(other)() { f\(index)[\(sample.rawValue)]() }", "\(constraint.rawValue) · \(sample.rawValue)", constraint.admits(sample))
            }
            for (other, operation) in ConstraintSketch.Operation.allCases.enumerated() {
                let answer = operation == .equal || operation == .less ? "bool" : "T"
                add("func o\(index)_\(other)[T \(constraint.rawValue)](a, b T) \(answer) { return a \(operation.rawValue) b }", "\(constraint.rawValue) · \(operation.rawValue)", constraint.allows(operation))
            }
        }
        let output = try go(["build", "-gcflags=-e", "."], ["figura.go": source], mayFail: true)
        let compiler = Set(output.compactMap { $0.firstMatch(of: /figura\.go:(\d+):/).flatMap { names[Int($0.1)!] } })
        #expect(compiler == refused, "only the compiler refuses: \(compiler.subtracting(refused)); only the drawing: \(refused.subtracting(compiler))")
    }

    @Test func iotaCountsLikeTheCompiler() throws {
        let sketches = IotaSketch.Rule.allCases.flatMap { rule in
            [nil, "Nova"].map { IotaSketch(rule, names: rule == .bytes ? ["_", "KB", "MB", "GB"] : ["A", "B", "C", "D"], inserted: $0) }
        }
        var source = "package main\n\nimport \"fmt\"\n\nfunc main() {\n"
        for sketch in sketches {
            source += "\t{\n\t\tconst (\n"
            for index in sketch.lines.indices { source += "\t\t\t\(sketch.written(index))\n" }
            source += "\t\t)\n\t\tfmt.Println(\(sketch.lines.map { $0.name == "_" ? "\"_\"" : $0.name }.joined(separator: ", ")))\n\t}\n"
        }
        let output = try go(["run", "."], ["main.go": source + "}\n"])
        #expect(output == sketches.map { $0.lines.map { $0.name == "_" ? "_" : "\($0.value)" }.joined(separator: " ") })
    }

    /// The 64 combinations of the two permissions, in the four calculations and the two questions.
    @Test func flagsCombineLikeGo() throws {
        let output = try go(["run", "."], ["main.go": """
            package main

            import "fmt"

            func main() {
            \tfor p := range 8 {
            \t\tfor q := range 8 {
            \t\t\tfmt.Println(p|q, p&q, p&^q, p^q, p&q != 0, p&q == q)
            \t\t}
            \t}
            }
            """])
        #expect(output == (0..<64).map {
            let sketch = FlagSketch(mine: $0 / 8, asked: $0 % 8)
            return (FlagSketch.Operation.allCases.map { "\(sketch.result($0))" } + ["\(sketch.hasAny)", "\(sketch.hasAll)"]).joined(separator: " ")
        })
    }

    // MARK: Packages

    /// The files come from the figure's lines; each one goes through a function that records its
    /// turn and value.
    @Test(arguments: InitSketch.Program.allCases, AppLanguage.allCases) func packagesGetReadyInThisOrder(_ program: InitSketch.Program, _ lang: AppLanguage) throws {
        let sketch = InitSketch(program, lang)
        var files = ["nota/nota.go": "package nota\n\nimport \"fmt\"\n\nfunc De[T any](linha string, valor T) T {\n\tfmt.Println(linha, valor)\n\treturn valor\n}\n"]
        for package in sketch.packages {
            let imports = ["exercise/nota"] + (package.imports.map { ["exercise/\($0)"] } ?? []) + (package.name == "main" ? ["fmt"] : [])
            var source = "package \(package.name)\n\nimport (\n" + imports.map { "\t\"\($0)\"\n" }.joined() + ")\n"
            for (index, row) in package.rows.enumerated() {
                let label = "\"\(package.name) \(index)\""
                if row.code.hasPrefix("var ") {
                    let parts = row.code.components(separatedBy: " = ")
                    source += "\n\(parts[0]) = nota.De(\(label), \(parts[1]))\n"
                } else if let variable = row.variable {
                    source += "\n\(row.code.dropLast(2)); nota.De(\(label), \(variable)) }\n"
                } else {
                    source += "\n\(row.code)\n"
                }
            }
            files[package.name == "main" ? "main.go" : "\(package.name)/\(package.name).go"] = source
        }
        guard let order = sketch.order else {
            #expect(try go(["build", "."], files, mayFail: true).last?.hasSuffix("import cycle not allowed") == true)
            return
        }
        #expect(try go(["run", "."], files) == order.map {
            let row = sketch.packages[$0.package].rows[$0.row]
            return row.variable == nil ? row.value : "\(sketch.packages[$0.package].name) \($0.row) \(row.value)"
        })
    }

    /// A fake repository on disk: A asks for one version of C, B asks for v1.5, and there is a
    /// v1.9, which only gets in if the module itself asks for it.
    @Test(arguments: [3, 5, 7], [nil, 9]) func versionIsTheHighestMinimum(_ asked: Int, _ direct: Int?) throws {
        let folder = FileManager.default.temporaryDirectory.appending(path: "learn-go-proxy-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        func publish(_ module: String, _ version: String, _ needs: String = "") throws {
            let place = folder.appending(path: "\(module)/@v")
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            try "module \(module)\n\ngo 1.25\n\(needs)".write(to: place.appending(path: "\(version).mod"), atomically: true, encoding: .utf8)
            try "{\"Version\":\"\(version)\"}".write(to: place.appending(path: "\(version).info"), atomically: true, encoding: .utf8)
        }
        try publish("exemplo.com/a", "v1.2.0", "\nrequire exemplo.com/c v1.\(asked).0\n")
        try publish("exemplo.com/b", "v1.0.0", "\nrequire exemplo.com/c v1.5.0\n")
        for version in VersionSketch.published { try publish("exemplo.com/c", "v1.\(version).0") }
        let output = try go(["list", "-mod=mod", "-m", "exemplo.com/c"],
                            ["go.mod": "module exercise\n\ngo 1.25\n\nrequire (\n\texemplo.com/a v1.2.0\n\texemplo.com/b v1.0.0\n\(direct.map { "\texemplo.com/c v1.\($0).0\n" } ?? ""))\n"],
                            environment: ["GOPROXY": "file://\(folder.path)", "GONOSUMDB": "*", "GOFLAGS": "-mod=mod", "GONOSUMCHECK": "1", "GOSUMDB": "off", "GOMODCACHE": folder.appending(path: "cache").path])
        #expect(output == ["exemplo.com/c v1.\(VersionSketch.chosen([asked, 5] + (direct.map { [$0] } ?? []))).0"])
    }
}
