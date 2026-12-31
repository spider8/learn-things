// The paint list against the pixels: the same page drawn by WebKit and, on a <canvas> of the same
// WebKit, by the list the reference engine builds. Backgrounds and borders have to match pixel for
// pixel; in text, the canvas and WebKit draw the letters with the same CoreText, and what is left
// is the antialiased edge of some letter.
//
//   swift tools/browser/paint.swift            40 random pages
//   swift tools/browser/paint.swift 10 500     10 pages, starting from seed 500
//
// Writes both images and the difference to .build/paint/ when a page goes over the limit.

import AppKit
import JavaScriptCore
import WebKit

let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../..").standardized
func source(_ path: String) -> String { try! String(contentsOf: repo.appendingPathComponent(path), encoding: .utf8) }

let args = Array(CommandLine.arguments.dropFirst())
let pageFile = args.firstIndex(of: "--page").map { args[$0 + 1] }
let numbers = args.compactMap { Int($0) }
let count = pageFile == nil ? (numbers.first ?? 40) : 1
let start = numbers.count > 1 ? numbers[1] : 0
let width = 800.0
let height = 900.0

let ctx = JSContext()!
ctx.exceptionHandler = { _, e in print("JS:", e!.toString()!); exit(1) }
ctx.evaluateScript("var self = this;")
ctx.evaluateScript(source("Resources/shared/js/sucrase.js"))
for file in ["fonts.ts", "kernel.ts", "pieces.ts", "reference.ts"] {
    let js = ctx.objectForKeyedSubscript("__tsStrip").call(withArguments: [source("Resources/browser/js/" + file)])!.toString()!
    ctx.evaluateScript(js, withSourceURL: URL(string: file))
}
ctx.evaluateScript(source("tools/browser/pages.js"))

// The engine's side: the paint list turns into canvas calls. It is what the pocket Browser will do.
let canvasPage = """
<!doctype html><html style="overflow:hidden"><body style="margin:0"><canvas id=c style="display:block;width:\(Int(width))px;height:\(Int(height))px"></canvas>
<script>
// Numa tela de 2 pixels por ponto a foto do WebKit também sai em dobro: o canvas acompanha.
const dpr = window.devicePixelRatio || 1;
const canvas = document.getElementById('c');
canvas.width = \(Int(width)) * dpr; canvas.height = \(Int(height)) * dpr;
const c = canvas.getContext('2d');
c.scale(dpr, dpr);
c.fillStyle = BACKDROP; c.fillRect(0, 0, \(width), \(height));
const snap = v => Math.round(v * dpr) / dpr;
for (const item of DISPLAY) {
  c.fillStyle = `rgba(${item.color[0]}, ${item.color[1]}, ${item.color[2]}, ${item.color[3]})`;
  // Como o WebKit ao pintar: as bordas de um retângulo vão para o pixel inteiro mais próximo, e a
  // linha de base do texto também; na horizontal o texto fica onde está.
  if (item.type === 'rect') {
    const x0 = snap(item.x), y0 = snap(item.y);
    c.fillRect(x0, y0, snap(item.x + item.width) - x0, snap(item.y + item.height) - y0);
  } else {
    c.font = `${item.font.style} ${item.font.weight} ${item.font.size}px ${item.font.family}`;
    c.fillText(item.text, item.x, snap(item.y));
  }
}
</script></body></html>
"""

struct Pixels {
    let data: [UInt8]
    let width: Int, height: Int
    init(_ image: NSImage) {
        let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil)!
        width = cg.width
        height = cg.height
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        context.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        data = bytes
    }
}

func save(_ image: NSImage, _ name: String) {
    let dir = repo.appendingPathComponent(".build/paint")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let rep = NSBitmapImageRep(data: image.tiffRepresentation!)!
    try? rep.representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name))
}

final class Judge: NSObject, WKNavigationDelegate {
    let web = WKWebView(frame: NSRect(x: 0, y: 0, width: width, height: height))
    var index = start
    var phase = 0
    var page = ""
    var webkit: NSImage?
    var clean = 0
    var worst = 0.0

    func next() {
        if index == start + count { finish() }
        page = pageFile.map { try! String(contentsOfFile: $0, encoding: .utf8) } ?? ctx.evaluateScript("Pages.make(\(index))").toString()
        phase = 0
        // Link underlining is outside the subset: the WebKit side goes without it. The rule goes at
        // the end, so as not to take the doctype off the start and throw the page into quirks mode.
        web.loadHTMLString(page + "<style>a { text-decoration: none }</style>", baseURL: nil)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        let config = WKSnapshotConfiguration()
        config.rect = CGRect(x: 0, y: 0, width: width, height: height)
        config.snapshotWidth = NSNumber(value: width)
        webView.takeSnapshot(with: config) { image, error in
            guard let image else { print("snapshot:", error!); exit(1) }
            if self.phase == 0 {
                self.webkit = image
                self.phase = 1
                ctx.setObject(self.page, forKeyedSubscript: "PAGE" as NSString)
                ctx.evaluateScript("var RENDERED = render(PAGE, \(width), __reference)")
                let display = ctx.evaluateScript("JSON.stringify(RENDERED.display)").toString()!
                let backdrop = ctx.evaluateScript("JSON.stringify(colorText(canvasColor(RENDERED.root)))").toString()!
                webView.loadHTMLString(canvasPage.replacingOccurrences(of: "<script>", with: "<script>const DISPLAY = \(display), BACKDROP = \(backdrop);"), baseURL: nil)
            } else {
                self.compare(self.webkit!, image)
                self.index += 1
                self.next()
            }
        }
    }

    // A pixel counts as different when some channel changes by more than 8 out of 255. Outside text
    // there can be none; in text, the tolerated fraction is small.
    func compare(_ a: NSImage, _ b: NSImage) {
        let p = Pixels(a), q = Pixels(b)
        var differ = 0, strong = 0
        for i in stride(from: 0, to: min(p.data.count, q.data.count), by: 4) {
            let d = (0..<3).map { abs(Int(p.data[i + $0]) - Int(q.data[i + $0])) }.max()!
            if d > 8 { differ += 1 }
            if d > 128 { strong += 1 }
        }
        if CommandLine.arguments.contains("--where") {
            // The 40 px cells with the most very different pixels.
            var cells: [String: Int] = [:]
            for i in stride(from: 0, to: min(p.data.count, q.data.count), by: 4) {
                let d = (0..<3).map { abs(Int(p.data[i + $0]) - Int(q.data[i + $0])) }.max()!
                if d > 128 { let px = (i / 4) % p.width, py = (i / 4) / p.width; cells["\(px / 40 * 40),\(py / 40 * 40)", default: 0] += 1 }
            }
            print("  cells:", cells.sorted { $0.value > $1.value }.prefix(6).map { "\($0.key)=\($0.value)" }.joined(separator: " "))
        }
        let share = Double(differ) / Double(p.width * p.height)
        worst = max(worst, share)
        if share < 0.002 && strong < 40 {
            clean += 1
        } else {
            print(String(format: "page %d: %.3f%% of pixels differ, %d strongly", index, share * 100, strong))
            save(a, "page-\(index)-webkit.png")
            save(b, "page-\(index)-engine.png")
        }
    }

    func finish() {
        print(String(format: "%d pages, %d within the limit; worst %.3f%% of pixels", count, clean, worst * 100))
        exit(clean == count ? 0 : 1)
    }
}

let app = NSApplication.shared
let judge = Judge()
judge.web.navigationDelegate = judge
judge.next()
app.run()
