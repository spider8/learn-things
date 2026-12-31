import AppKit
import CodeCore
import GoCore
import LearnCore
import LearnUI
import ShellCore
import SwiftUI
import Testing
@testable import CodeUI

/// With `CHAPTER_DRAWINGS=<pasta>`, saves a picture of each cheat sheet, folder tree and struct in
/// the chapters: wide, narrow, light and with text at 150%. `ONLY=<capítulos>` captures only those.
@MainActor
@Test(.enabled(if: ProcessInfo.processInfo.environment["CHAPTER_DRAWINGS"] != nil))
func photographChapterDrawings() async throws {
    let environment = ProcessInfo.processInfo.environment
    let folder = URL(fileURLWithPath: environment["CHAPTER_DRAWINGS"]!)
    let only = environment["ONLY"].map { Set($0.split(separator: ",").map(String.init)) }
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    let engines: [any CodeLanguage] = [GoLanguage(), ShellLanguage()]
    for engine in engines {
        for language in AppLanguage.allCases {
            for chapter in try engine.loadCourse(language).chapters where only?.contains(chapter.id) ?? true {
                let blocks = engine.examples(in: chapter.text).filter { ["cola", "pastas", "alinhamento"].contains($0.language) }
                for (index, block) in blocks.enumerated() {
                    let shots: [(width: CGFloat, dark: Bool, scale: CGFloat)] = [(780, true, 1), (388, language == .pt, 1), (780, false, 1.5)]
                    for shot in shots {
                        let view = MarkdownExample(info: block.info, source: block.display, size: 17 * shot.scale, minimumWidth: shot.width)
                            .environment(\.codeLanguage, engine)
                            .environment(\.appLanguage, language)
                            .environment(\.textScale, shot.scale)
                        let file = "\(chapter.id)-\(block.language)\(index + 1)-\(language.rawValue)-\(Int(shot.width))\(shot.scale > 1 ? "-big" : "")\(shot.dark ? "" : "-light").png"
                        try await photograph(view, width: shot.width, dark: shot.dark).write(to: folder.appending(path: file))
                    }
                }
            }
        }
    }
}

@MainActor
private func photograph(_ view: some View, width: CGFloat, dark: Bool) async throws -> Data {
    let host = NSHostingView(rootView: view.frame(width: width).padding(12).background(dark ? Color(hex: 0x1E1E1E) : .white))
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width + 24, height: 400), styleMask: .borderless, backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
    window.contentView = host
    for _ in 0..<3 {
        host.layoutSubtreeIfNeeded()
        try await Task.sleep(for: .milliseconds(20))
        window.setContentSize(host.fittingSize)
    }
    let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
    host.cacheDisplay(in: host.bounds, to: bitmap)
    return try #require(bitmap.representation(using: .png, properties: [:]))
}
