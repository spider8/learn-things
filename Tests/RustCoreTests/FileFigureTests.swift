import LearnCore
import Testing
@testable import RustUI

@Suite(.enabled(if: toolchain != nil)) struct FileFigureTests {
    /// The real `BufReader`, with the same capacity, makes the same requests to what is underneath it.
    @Test(arguments: AppLanguage.allCases) func theBufferAsksLikeBufReader(_ lang: AppLanguage) async throws {
        let printed = try await RustProbe.lines("""
        use std::io::{self, BufRead, BufReader, Read};

        struct Watched<'a>(&'a [u8]);
        impl Read for Watched<'_> {
            fn read(&mut self, buffer: &mut [u8]) -> io::Result<usize> {
                let got = self.0.read(buffer)?;
                println!("{} {got}", buffer.len());
                Ok(got)
            }
        }

        fn main() {
            for size in \(BufferedRead.sizes) {
                let mut reader = BufReader::with_capacity(size, Watched(\(BufferedRead.text(lang).debugDescription).as_bytes()));
                let mut line = String::new();
                while reader.read_line(&mut line).unwrap() > 0 {
                    println!("= {} {}", line.trim_end(), reader.buffer().len());
                    line.clear();
                }
            }
        }
        """)
        let runs = BufferedRead.sizes.map { BufferedRead(capacity: $0, lang) }
        #expect(printed.filter { !$0.hasPrefix("=") } == runs.flatMap { $0.requests.map { "\($0.size) \($0.got)" } })
        // The finished lines and what is left in the buffer at each one.
        let lines = runs.flatMap { run in
            run.steps.filter { $0.gives && run.bytes[$0.line.upperBound - 1] == 10 }.map { step in
                "= \(String(decoding: run.bytes[step.line].dropLast(), as: UTF8.self)) \(step.buffer.upperBound - step.taken)"
            }
        }
        #expect(printed.filter { $0.hasPrefix("=") } == lines)
        #expect(runs.allSatisfy { $0.steps.last!.calls == $0.requests.count })
    }

    /// The folder after each call. The power failure can't be proved here: it comes from the documentation.
    @Test(arguments: SafeSave.Mode.allCases) func theFolderAfterEachCall(_ mode: SafeSave.Mode) async throws {
        let steps = SafeSave(mode, .pt).steps, new = SafeSave.new(.pt), half = SafeSave.half(.pt)
        let target = mode == .direct ? "config" : "temporary"
        var program = """
        use std::fs::{self, File};
        use std::io::Write;
        use std::path::Path;
        fn show(path: &Path) { println!("[{}]", fs::read_to_string(path).unwrap_or("-".into())); }
        fn main() {
            let folder = std::env::temp_dir().join(format!("learnrust-figure-{}", std::process::id()));
            fs::create_dir_all(&folder).unwrap();
            let config = folder.join("config.json");
            let temporary = folder.join("config.json.tmp");
            fs::write(&config, \(SafeSave.old(.pt).debugDescription)).unwrap();
            show(&config); show(&temporary);

        """
        var written = false
        for step in steps.dropFirst() {
            switch step.call {
            case "File::create": program += "let mut file = File::create(&\(target)).unwrap();\n"
            case "write_all":
                program += "file.write_all(\((written ? String(new.dropFirst(half.count)) : half).debugDescription).as_bytes()).unwrap();\n"
                written = true
            case "sync_all": program += "file.sync_all().unwrap();\n"
            default: program += "fs::rename(&temporary, &config).unwrap();\n"
            }
            program += "show(&config); show(&temporary);\n"
        }
        let printed = try await RustProbe.lines(program + "fs::remove_dir_all(folder).unwrap(); }")
        #expect(printed == steps.flatMap { ["[\($0.config)]", "[\($0.temporary ?? "-")]"] })
        for step in steps {
            let kept: SafeSave.Remains = step.config == new ? .new : step.config == SafeSave.old(.pt) ? .old : .broken
            #expect(step.crash == kept)
        }
    }
}
