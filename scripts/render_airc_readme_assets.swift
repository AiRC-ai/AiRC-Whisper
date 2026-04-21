import AppKit
import Foundation

struct Theme {
    static let bg = NSColor(calibratedRed: 0.02, green: 0.10, blue: 0.16, alpha: 1.0)
    static let bgAlt = NSColor(calibratedRed: 0.05, green: 0.16, blue: 0.23, alpha: 1.0)
    static let card = NSColor(calibratedRed: 0.10, green: 0.29, blue: 0.38, alpha: 1.0)
    static let cardAlt = NSColor(calibratedRed: 0.08, green: 0.23, blue: 0.31, alpha: 1.0)
    static let border = NSColor(calibratedRed: 0.23, green: 0.57, blue: 0.73, alpha: 0.60)
    static let cyan = NSColor(calibratedRed: 0.37, green: 0.92, blue: 0.99, alpha: 1.0)
    static let text = NSColor(calibratedWhite: 0.97, alpha: 1.0)
    static let muted = NSColor(calibratedWhite: 0.82, alpha: 0.95)
    static let faint = NSColor(calibratedWhite: 0.72, alpha: 0.95)
    static let success = NSColor(calibratedRed: 0.45, green: 0.92, blue: 0.70, alpha: 1.0)
}

struct Renderer {
    let size = NSSize(width: 1280, height: 900)
    let outputDir: URL
    let icon: NSImage?

    func renderAll() throws {
        try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)
        try renderOverview()
        try renderResults()
    }

    private func renderOverview() throws {
        let image = NSImage(size: size)
        image.lockFocus()
        drawBackground()
        drawHeader(title: "AiRC Whisper", subtitle: "Offline Apple Silicon transcription with native AVFoundation media conversion.")
        drawDropZone(title: "Drop an MP4 / MOV / M4A / MP3 / WAV file here", subtitle: "or click Choose File", selected: "example-podcast-episode.mp4")
        drawSettingsCard(status: "Bundled", model: "base.en", modelDetail: "English-only, recommended default balance", progress: 0.72, statusTitle: "Converting media", statusDetail: "Native macOS conversion is preparing 16 kHz mono WAV audio.", mode: "Apple Silicon Metal default", output: "~/Documents/AiRC Whisper Exports/example-podcast-episode_transcript")
        drawBottomTabs(title: "Transcript", leftText: "Drop a file or choose one to begin.\n\nBalanced is the recommended preset for most users.\n\nExtra models can be downloaded on demand inside the app.", rightTitle: "Live Log", rightText: "[APP] STATUS Model already bundled: base.en\n[APP] STAGE convert\n[APP] STATUS Converting media with macOS AVFoundation\n[APP] STAGE transcribe")
        image.unlockFocus()
        try write(image: image, name: "airc-whisper-overview.png")
    }

    private func renderResults() throws {
        let image = NSImage(size: size)
        image.lockFocus()
        drawBackground()
        drawHeader(title: "AiRC Whisper", subtitle: "Metal-accelerated transcription complete, with transcript previews inside the app.")
        drawDropZone(title: "Ready to transcribe another file", subtitle: "Drag in a new media file or choose one from Finder", selected: "samples/jfk.mp3")
        drawSettingsCard(status: "Downloaded", model: "small.en", modelDetail: "English-only, better quality, still practical", progress: 1.0, statusTitle: "Complete", statusDetail: "Transcript, subtitles, and JSON were written successfully.", mode: "Apple Silicon Metal default", output: "~/Documents/AiRC Whisper Exports/jfk")
        drawBottomTabs(title: "Transcript", leftText: "And so my fellow Americans, ask not what your country can do for you, ask what you can do for your country.", rightTitle: "JSON", rightText: "{\n  \"system\": \"AiRC Whisper\",\n  \"model\": \"base.en\",\n  \"mode\": \"metal\",\n  \"status\": \"complete\"\n}")
        image.unlockFocus()
        try write(image: image, name: "airc-whisper-results.png")
    }

    private func drawBackground() {
        Theme.bg.setFill()
        NSRect(origin: .zero, size: size).fill()

        let gradient = NSGradient(colors: [
            Theme.bgAlt.withAlphaComponent(0.90),
            Theme.bg.withAlphaComponent(0.98)
        ])!
        gradient.draw(in: NSRect(x: 0, y: 520, width: size.width, height: 380), angle: -90)

        for i in stride(from: 0, to: Int(size.width), by: 160) {
            let alpha = CGFloat((i / 160) % 2 == 0 ? 0.035 : 0.02)
            Theme.cyan.withAlphaComponent(alpha).setStroke()
            let path = NSBezierPath()
            path.move(to: NSPoint(x: CGFloat(i), y: 0))
            path.line(to: NSPoint(x: CGFloat(i) + 160, y: size.height))
            path.lineWidth = 1
            path.stroke()
        }
    }

    private func drawHeader(title: String, subtitle: String) {
        let rect = NSRect(x: 30, y: 784, width: 1220, height: 86)
        drawCard(rect)
        if let icon {
            icon.draw(in: NSRect(x: 52, y: 802, width: 52, height: 52))
        } else {
            drawCircleBadge(NSRect(x: 52, y: 802, width: 52, height: 52), text: "A")
        }
        drawText(title, rect: NSRect(x: 122, y: 824, width: 420, height: 28), size: 28, weight: .bold, color: Theme.text)
        drawText(subtitle, rect: NSRect(x: 122, y: 797, width: 670, height: 22), size: 14, weight: .regular, color: Theme.muted)
        drawPill(text: "Metal GPU default", rect: NSRect(x: 1010, y: 823, width: 190, height: 26), fill: Theme.cyan.withAlphaComponent(0.18), textColor: Theme.cyan)
        drawText("Bundled base.en • extra models on demand", rect: NSRect(x: 860, y: 797, width: 340, height: 18), size: 12, weight: .medium, color: Theme.faint, align: .right)
    }

    private func drawDropZone(title: String, subtitle: String, selected: String) {
        let zone = NSRect(x: 30, y: 624, width: 1220, height: 130)
        drawDashedCard(zone, fill: Theme.cardAlt)
        drawText(title, rect: NSRect(x: 60, y: 692, width: 900, height: 32), size: 28, weight: .bold, color: Theme.text)
        drawText(subtitle, rect: NSRect(x: 60, y: 664, width: 440, height: 22), size: 16, weight: .regular, color: Theme.muted)
        drawPill(text: "Choose File", rect: NSRect(x: 1050, y: 672, width: 140, height: 34), fill: Theme.cyan, textColor: Theme.bg)

        let selectedCard = NSRect(x: 30, y: 570, width: 1220, height: 42)
        drawCard(selectedCard)
        drawText("Selected file", rect: NSRect(x: 50, y: 585, width: 100, height: 16), size: 11, weight: .semibold, color: Theme.faint)
        drawText(selected, rect: NSRect(x: 152, y: 582, width: 1060, height: 20), size: 14, weight: .medium, color: Theme.text)
    }

    private func drawSettingsCard(status: String, model: String, modelDetail: String, progress: CGFloat, statusTitle: String, statusDetail: String, mode: String, output: String) {
        let card = NSRect(x: 30, y: 360, width: 1220, height: 190)
        drawCard(card)
        drawText("Simple settings", rect: NSRect(x: 50, y: 515, width: 240, height: 30), size: 21, weight: .bold, color: Theme.text)
        drawText("Balanced is best for most people. Apple Silicon uses Metal automatically.", rect: NSRect(x: 620, y: 520, width: 600, height: 18), size: 13, weight: .regular, color: Theme.muted, align: .right)

        drawField(label: "Preset", value: "Balanced", rect: NSRect(x: 50, y: 450, width: 150, height: 52))
        drawField(label: "Model", value: model, rect: NSRect(x: 214, y: 450, width: 180, height: 52))
        drawField(label: "Action", value: "Download Model", rect: NSRect(x: 408, y: 450, width: 180, height: 52), accent: true)
        drawField(label: "Language", value: "en or auto", rect: NSRect(x: 602, y: 450, width: 150, height: 52))
        drawField(label: "Threads", value: "Auto", rect: NSRect(x: 766, y: 450, width: 90, height: 52))

        drawPill(text: status, rect: NSRect(x: 50, y: 417, width: 110, height: 22), fill: status == "Bundled" ? Theme.success.withAlphaComponent(0.14) : Theme.cyan.withAlphaComponent(0.16), textColor: status == "Bundled" ? Theme.success : Theme.cyan)
        drawText(modelDetail, rect: NSRect(x: 170, y: 419, width: 650, height: 18), size: 13, weight: .regular, color: Theme.text)
        drawText("\(model) • recommended", rect: NSRect(x: 920, y: 419, width: 280, height: 18), size: 12, weight: .medium, color: Theme.faint, align: .right)

        drawToggle(text: "Translate to English", rect: NSRect(x: 50, y: 390, width: 170, height: 20), on: false)
        drawToggle(text: "CPU only", rect: NSRect(x: 230, y: 390, width: 110, height: 20), on: false)
        drawToggle(text: "Keep temp WAV", rect: NSRect(x: 350, y: 390, width: 130, height: 20), on: false)
        drawPill(text: "Show Advanced", rect: NSRect(x: 1060, y: 386, width: 140, height: 28), fill: Theme.cardAlt, textColor: Theme.text)

        let progressCard = NSRect(x: 30, y: 214, width: 596, height: 124)
        drawCard(progressCard)
        drawText(statusTitle, rect: NSRect(x: 52, y: 289, width: 280, height: 28), size: 28, weight: .bold, color: Theme.text)
        drawText(statusDetail, rect: NSRect(x: 52, y: 265, width: 480, height: 18), size: 14, weight: .regular, color: Theme.muted)
        drawProgressBar(rect: NSRect(x: 52, y: 236, width: 520, height: 16), progress: progress)
        drawText("Stage: \(statusTitle == "Complete" ? "complete" : "convert")", rect: NSRect(x: 52, y: 214, width: 120, height: 16), size: 13, weight: .medium, color: Theme.text)
        drawText("Elapsed: \(statusTitle == "Complete" ? "11s" : "7s")", rect: NSRect(x: 190, y: 214, width: 110, height: 16), size: 13, weight: .medium, color: Theme.text)
        drawText("ETA: \(statusTitle == "Complete" ? "—" : "~3s")", rect: NSRect(x: 320, y: 214, width: 100, height: 16), size: 13, weight: .medium, color: Theme.text)

        let stats = NSRect(x: 654, y: 214, width: 596, height: 124)
        drawCard(stats)
        drawText("Stats", rect: NSRect(x: 676, y: 292, width: 120, height: 22), size: 18, weight: .bold, color: Theme.text)
        drawText("File: sample media", rect: NSRect(x: 676, y: 268, width: 540, height: 16), size: 13, weight: .medium, color: Theme.text)
        drawText("Input: \(statusTitle == "Complete" ? "samples/jfk.mp3" : "example-podcast-episode.mp4")", rect: NSRect(x: 676, y: 246, width: 540, height: 16), size: 13, weight: .regular, color: Theme.text)
        drawText("Mode: \(mode)", rect: NSRect(x: 676, y: 224, width: 540, height: 16), size: 13, weight: .regular, color: Theme.text)
        drawText("Model: \(model) • \(status)", rect: NSRect(x: 676, y: 202, width: 540, height: 16), size: 13, weight: .regular, color: Theme.text)
        drawText("Output: \(output)", rect: NSRect(x: 676, y: 180, width: 540, height: 16), size: 13, weight: .regular, color: Theme.text)
    }

    private func drawBottomTabs(title: String, leftText: String, rightTitle: String, rightText: String) {
        let rect = NSRect(x: 30, y: 28, width: 1220, height: 168)
        drawCard(rect)

        let tabs = ["Transcript", "SRT", "JSON", "Log"]
        for (idx, tab) in tabs.enumerated() {
            let tabRect = NSRect(x: 52 + CGFloat(idx) * 92, y: 168, width: 84, height: 28)
            let active = tab == title
            drawPill(text: tab, rect: tabRect, fill: active ? Theme.cyan.withAlphaComponent(0.18) : Theme.cardAlt, textColor: active ? Theme.cyan : Theme.text)
        }

        let leftRect = NSRect(x: 52, y: 52, width: 560, height: 96)
        drawInset(leftRect)
        drawWrappedText(leftText, rect: NSRect(x: 68, y: 66, width: 528, height: 68), size: 14, weight: .regular, color: Theme.text)

        drawText(rightTitle, rect: NSRect(x: 650, y: 150, width: 220, height: 18), size: 13, weight: .semibold, color: Theme.muted)
        let rightRect = NSRect(x: 648, y: 52, width: 568, height: 96)
        drawInset(rightRect)
        drawWrappedText(rightText, rect: NSRect(x: 664, y: 66, width: 536, height: 68), size: 13, weight: .regular, color: Theme.text)
    }

    private func drawCard(_ rect: NSRect) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 20, yRadius: 20)
        Theme.card.setFill()
        path.fill()
        Theme.border.setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private func drawInset(_ rect: NSRect) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 14, yRadius: 14)
        Theme.cardAlt.setFill()
        path.fill()
        Theme.border.withAlphaComponent(0.3).setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private func drawDashedCard(_ rect: NSRect, fill: NSColor) {
        let path = NSBezierPath(roundedRect: rect, xRadius: 24, yRadius: 24)
        fill.setFill()
        path.fill()
        Theme.border.setStroke()
        let dash: [CGFloat] = [10, 6]
        path.setLineDash(dash, count: 2, phase: 0)
        path.lineWidth = 2
        path.stroke()
    }

    private func drawCircleBadge(_ rect: NSRect, text: String) {
        let path = NSBezierPath(ovalIn: rect)
        Theme.cyan.withAlphaComponent(0.18).setFill()
        path.fill()
        Theme.cyan.setStroke()
        path.lineWidth = 1
        path.stroke()
        drawText(text, rect: NSRect(x: rect.minX, y: rect.minY + 10, width: rect.width, height: 28), size: 28, weight: .bold, color: Theme.cyan, align: .center)
    }

    private func drawPill(text: String, rect: NSRect, fill: NSColor, textColor: NSColor) {
        let path = NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2)
        fill.setFill()
        path.fill()
        drawText(text, rect: NSRect(x: rect.minX + 10, y: rect.minY + (rect.height - 16) / 2 - 1, width: rect.width - 20, height: 16), size: 13, weight: .semibold, color: textColor, align: .center)
    }

    private func drawField(label: String, value: String, rect: NSRect, accent: Bool = false) {
        drawText(label, rect: NSRect(x: rect.minX, y: rect.maxY + 8, width: rect.width, height: 14), size: 12, weight: .semibold, color: Theme.faint)
        let fill = accent ? Theme.cyan.withAlphaComponent(0.18) : Theme.cardAlt
        let textColor = accent ? Theme.cyan : Theme.text
        let path = NSBezierPath(roundedRect: rect, xRadius: 10, yRadius: 10)
        fill.setFill()
        path.fill()
        Theme.border.withAlphaComponent(accent ? 0.6 : 0.25).setStroke()
        path.lineWidth = 1
        path.stroke()
        drawText(value, rect: NSRect(x: rect.minX + 12, y: rect.minY + 17, width: rect.width - 24, height: 18), size: 14, weight: .medium, color: textColor)
    }

    private func drawToggle(text: String, rect: NSRect, on: Bool) {
        let toggleRect = NSRect(x: rect.minX, y: rect.minY + 1, width: 34, height: 18)
        let path = NSBezierPath(roundedRect: toggleRect, xRadius: 9, yRadius: 9)
        (on ? Theme.cyan : Theme.cardAlt).setFill()
        path.fill()
        Theme.border.withAlphaComponent(0.4).setStroke()
        path.stroke()

        let knob = NSRect(x: on ? toggleRect.maxX - 17 : toggleRect.minX + 1, y: toggleRect.minY + 1, width: 16, height: 16)
        NSColor.white.setFill()
        NSBezierPath(ovalIn: knob).fill()
        drawText(text, rect: NSRect(x: rect.minX + 44, y: rect.minY, width: rect.width - 44, height: 18), size: 13, weight: .medium, color: Theme.text)
    }

    private func drawProgressBar(rect: NSRect, progress: CGFloat) {
        let bgPath = NSBezierPath(roundedRect: rect, xRadius: rect.height / 2, yRadius: rect.height / 2)
        Theme.cardAlt.setFill()
        bgPath.fill()

        let inner = NSRect(x: rect.minX, y: rect.minY, width: max(14, rect.width * progress), height: rect.height)
        let gradient = NSGradient(colors: [Theme.cyan.withAlphaComponent(0.85), Theme.success.withAlphaComponent(0.85)])!
        gradient.draw(in: NSBezierPath(roundedRect: inner, xRadius: rect.height / 2, yRadius: rect.height / 2), angle: 0)
    }

    private func drawText(_ text: String, rect: NSRect, size: CGFloat, weight: NSFont.Weight, color: NSColor, align: NSTextAlignment = .left) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = align
        paragraph.lineBreakMode = .byTruncatingTail
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        text.draw(in: rect, withAttributes: attributes)
    }

    private func drawWrappedText(_ text: String, rect: NSRect, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = .left
        paragraph.lineBreakMode = .byWordWrapping
        paragraph.lineSpacing = 2
        let attributes: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: size, weight: weight),
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        text.draw(in: rect, withAttributes: attributes)
    }

    private func write(image: NSImage, name: String) throws {
        guard let tiff = image.tiffRepresentation,
              let rep = NSBitmapImageRep(data: tiff),
              let png = rep.representation(using: .png, properties: [:]) else {
            throw NSError(domain: "AiRCReadmeAssets", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not encode PNG"])
        }
        try png.write(to: outputDir.appendingPathComponent(name))
    }
}

let fileManager = FileManager.default
let cwd = URL(fileURLWithPath: fileManager.currentDirectoryPath)
let outputDir = cwd.appendingPathComponent("docs/screenshots", isDirectory: true)
let candidates = [
    cwd.appendingPathComponent(".airc_whisper_build/AiRCWhisper.iconset/icon_512x512@2x.png"),
    cwd.appendingPathComponent(".airc_whisper_build/AiRCWhisper.iconset/icon_512x512.png"),
    cwd.appendingPathComponent("AiRC Whisper.app/Contents/Resources/AiRCWhisper.png"),
]
let icon = candidates.first(where: { fileManager.fileExists(atPath: $0.path) }).flatMap(NSImage.init(contentsOf:))

do {
    try Renderer(outputDir: outputDir, icon: icon).renderAll()
    print(outputDir.path)
} catch {
    fputs("Failed to render README assets: \(error)\n", stderr)
    exit(1)
}
