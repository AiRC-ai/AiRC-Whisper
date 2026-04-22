import AppKit
import Foundation

let AppName = "AiRC Whisper"

enum RunMode { case download, transcribe }

struct ModelOption {
    let name: String
    let detail: String
    let size: String
    let preset: String
}

let models: [ModelOption] = [
    .init(name: "tiny.en",        detail: "English-only, fastest draft transcripts",        size: "~75 MB",  preset: "Fast"),
    .init(name: "base.en",        detail: "English-only, recommended default balance",     size: "~142 MB", preset: "Balanced"),
    .init(name: "small.en",       detail: "English-only, better quality, still practical", size: "~466 MB", preset: "Best"),
    .init(name: "medium.en",      detail: "English-only, stronger quality, slower",        size: "~1.5 GB", preset: "Best"),
    .init(name: "tiny",           detail: "Fast multilingual option",                      size: "~75 MB",  preset: "Fast"),
    .init(name: "base",           detail: "Balanced multilingual option",                  size: "~142 MB", preset: "Balanced"),
    .init(name: "small",          detail: "Better multilingual quality",                   size: "~466 MB", preset: "Best"),
    .init(name: "medium",         detail: "High multilingual quality",                     size: "~1.5 GB", preset: "Best"),
    .init(name: "large-v3-turbo", detail: "Best quality, very large and slower",           size: "~6 GB",   preset: "Best"),
    .init(name: "large-v3",       detail: "Maximum quality, slower than turbo",            size: "~6 GB",   preset: "Best")
]

enum Theme {
    static let bg = NSColor(calibratedRed: 0.01, green: 0.08, blue: 0.13, alpha: 1.0)
    static let card = NSColor(calibratedRed: 0.06, green: 0.17, blue: 0.24, alpha: 1.0)
    static let cardAlt = NSColor(calibratedRed: 0.05, green: 0.13, blue: 0.18, alpha: 1.0)
    static let border = NSColor(calibratedRed: 0.14, green: 0.58, blue: 0.76, alpha: 0.42)
    static let text = NSColor(calibratedWhite: 0.97, alpha: 1.0)
    static let muted = NSColor(calibratedWhite: 0.84, alpha: 0.95)
    static let soft = NSColor(calibratedWhite: 0.70, alpha: 0.95)
    static let accent = NSColor(calibratedRed: 0.12, green: 0.76, blue: 0.95, alpha: 1.0)
    static let success = NSColor(calibratedRed: 0.55, green: 0.90, blue: 0.74, alpha: 1.0)
}

enum ButtonRole { case primary, secondary, quiet, danger }

func makeCard(_ frame: NSRect) -> NSView {
    let v = NSView(frame: frame)
    v.wantsLayer = true
    v.layer?.backgroundColor = Theme.card.cgColor
    v.layer?.cornerRadius = 18
    v.layer?.borderWidth = 1
    v.layer?.borderColor = Theme.border.cgColor
    v.layer?.shadowColor = NSColor.black.withAlphaComponent(0.20).cgColor
    v.layer?.shadowOpacity = 1
    v.layer?.shadowRadius = 10
    v.layer?.shadowOffset = CGSize(width: 0, height: -3)
    return v
}

func makeLabel(_ text: String, _ frame: NSRect, size: CGFloat = 13, weight: NSFont.Weight = .regular, color: NSColor = Theme.text, align: NSTextAlignment = .left) -> NSTextField {
    let l = NSTextField(labelWithString: text)
    l.frame = frame
    l.font = .systemFont(ofSize: size, weight: weight)
    l.textColor = color
    l.alignment = align
    l.lineBreakMode = .byTruncatingTail
    l.maximumNumberOfLines = 1
    return l
}

func makeWrappedLabel(_ text: String, _ frame: NSRect, size: CGFloat = 13, weight: NSFont.Weight = .regular, color: NSColor = Theme.text, align: NSTextAlignment = .left, maxLines: Int = 2) -> NSTextField {
    let l = NSTextField(wrappingLabelWithString: text)
    l.frame = frame
    l.font = .systemFont(ofSize: size, weight: weight)
    l.textColor = color
    l.alignment = align
    l.lineBreakMode = .byWordWrapping
    l.maximumNumberOfLines = maxLines
    return l
}

final class DropView: NSView {
    var onChoose: (() -> Void)?
    var onDropFile: ((URL) -> Void)?
    var hover = false { didSet { needsDisplay = true } }
    let chooseButton = NSButton(title: "Choose File", target: nil, action: nil)

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        registerForDraggedTypes([.fileURL])
        addSubview(makeLabel("Drop an MP4 / MOV / M4A / MP3 / WAV file here", NSRect(x: 0, y: 58, width: frameRect.width, height: 28), size: 24, weight: .bold, align: .center))
        addSubview(makeLabel("or click Choose File", NSRect(x: 0, y: 36, width: frameRect.width, height: 20), size: 15, color: Theme.muted, align: .center))
        chooseButton.frame = NSRect(x: (frameRect.width - 160) / 2, y: 10, width: 160, height: 32)
        chooseButton.bezelStyle = .rounded
        chooseButton.font = .systemFont(ofSize: 14, weight: .semibold)
        chooseButton.contentTintColor = Theme.bg
        if #available(macOS 11.0, *) {
            chooseButton.bezelColor = .systemCyan
        }
        chooseButton.target = self
        chooseButton.action = #selector(pick)
        addSubview(chooseButton)
    }

    required init?(coder: NSCoder) { fatalError() }
    @objc func pick() { onChoose?() }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        let p = NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 2), xRadius: 18, yRadius: 18)
        (hover ? Theme.cardAlt.blended(withFraction: 0.18, of: .systemCyan)! : Theme.cardAlt).setFill()
        p.fill()
        let dash: [CGFloat] = [10, 6]
        p.setLineDash(dash, count: 2, phase: 0)
        NSColor.white.withAlphaComponent(0.75).setStroke()
        p.lineWidth = 2
        p.stroke()
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { hover = true; return .copy }
    override func draggingExited(_ sender: NSDraggingInfo?) { hover = false }
    override func concludeDragOperation(_ sender: NSDraggingInfo?) { hover = false }
    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        hover = false
        guard let urls = sender.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL], let first = urls.first else { return false }
        onDropFile?(first)
        return true
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!
    var logWindow: NSWindow?
    var process: Process?
    var timer: Timer?
    var pulseTimer: Timer?
    var startedAt: Date?
    var lastProgress: Double = 0
    var currentMode: RunMode = .transcribe
    var selectedFileURL: URL?
    var outputBase: String?
    var advancedVisible = false

    var resourcesURL: URL { Bundle.main.resourceURL! }
    var supportURL: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("WhisperEasyRun", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }
    var runtimeModelDir: URL { resourcesURL.appendingPathComponent("runtime/models", isDirectory: true) }
    var downloadedModelDir: URL { supportURL.appendingPathComponent("models", isDirectory: true) }
    var fetcherModelDir: URL { supportURL.appendingPathComponent("model-fetcher/models", isDirectory: true) }
    var scriptURL: URL { resourcesURL.appendingPathComponent("whisper_bundled_run.sh") }

    let filePathField = NSTextField(string: "")
    let presetPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    let modelPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    let downloadButton = NSButton(title: "Download Model", target: nil, action: nil)
    let languageField = NSTextField(string: "")
    let threadsField = NSTextField(string: "")
    let translateCheckbox = NSButton(checkboxWithTitle: "Translate to English", target: nil, action: nil)
    let cpuOnlyCheckbox = NSButton(checkboxWithTitle: "CPU only", target: nil, action: nil)
    let keepWavCheckbox = NSButton(checkboxWithTitle: "Keep temp WAV", target: nil, action: nil)
    let advancedButton = NSButton(title: "Show Advanced", target: nil, action: nil)
    let languageTitleLabel = makeLabel("Language", NSRect(x: 548, y: 72, width: 80, height: 16), size: 12, weight: .semibold, color: Theme.muted)
    let threadsTitleLabel = makeLabel("Threads", NSRect(x: 712, y: 72, width: 80, height: 16), size: 12, weight: .semibold, color: Theme.muted)
    let settingsFooterLabel = makeLabel("Balanced uses the bundled base.en model and Apple Silicon Metal by default.", NSRect(x: 18, y: 14, width: 560, height: 16), size: 12, color: Theme.muted)
    let selectedHintLabel = makeLabel("Drop a file above or click Choose File", NSRect(x: 126, y: 10, width: 880, height: 22), size: 13, weight: .medium, color: Theme.soft)

    lazy var modelStatusLabel = makeLabel("Bundled", NSRect(x: 18, y: 10, width: 110, height: 18), size: 12, weight: .semibold, color: Theme.success)
    lazy var modelDescriptionLabel = makeLabel("English-only, recommended default balance", NSRect(x: 140, y: 10, width: 510, height: 18))
    lazy var modelMetaLabel = makeLabel("base.en • ~142 MB", NSRect(x: 706, y: 10, width: 140, height: 18), size: 12, color: Theme.muted, align: .right)

    let runButton = NSButton(title: "Transcribe", target: nil, action: nil)
    let stopButton = NSButton(title: "Stop", target: nil, action: nil)
    let revealButton = NSButton(title: "Reveal Output", target: nil, action: nil)
    let transcriptButton = NSButton(title: "Open Transcript", target: nil, action: nil)
    let logWindowButton = NSButton(title: "Open Log Window", target: nil, action: nil)

    lazy var statusHeadline = makeLabel("Ready When You Are", NSRect(x: 24, y: 68, width: 300, height: 28), size: 28, weight: .bold)
    lazy var detailStatus = makeLabel("Choose a file above to start an offline transcription run.", NSRect(x: 24, y: 46, width: 460, height: 20), size: 14, color: Theme.muted)
    lazy var stageLabel = makeLabel("Preset: Balanced", NSRect(x: 24, y: 16, width: 140, height: 18), size: 13, weight: .medium)
    lazy var elapsedLabel = makeLabel("Model: base.en", NSRect(x: 174, y: 16, width: 120, height: 18), size: 13, weight: .medium)
    lazy var etaLabel = makeLabel("Metal: ready", NSRect(x: 304, y: 16, width: 120, height: 18), size: 13, weight: .medium)
    let progressBar = NSProgressIndicator(frame: NSRect(x: 24, y: 84, width: 468, height: 16))

    lazy var fileInfoLabel = makeLabel("File: none selected", NSRect(x: 18, y: 60, width: 450, height: 18))
    lazy var inputLabel = makeLabel("Input: MP4, MOV, M4A, MP3, WAV", NSRect(x: 18, y: 42, width: 450, height: 18))
    lazy var modeLabel = makeLabel("Runtime: Metal default • base.en bundled", NSRect(x: 18, y: 24, width: 450, height: 18))
    lazy var modelInfoLabel = makeLabel("", NSRect.zero)
    lazy var outputLabel = makeLabel("Exports: next to source media • TXT / SRT / VTT / JSON", NSRect(x: 18, y: 6, width: 450, height: 18), size: 12, color: Theme.muted)
    lazy var exportsLabel = makeLabel("", NSRect.zero)

    let tabs = NSTabView(frame: NSRect(x: 24, y: 18, width: 1032, height: 184))
    let transcriptView = NSTextView()
    let srtView = NSTextView()
    let jsonView = NSTextView()
    let logView = NSTextView()
    let logView2 = NSTextView()

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        buildMenu()
        buildUI()
        applyAdvancedVisibility()
        refreshModelUI()
        loadPreviewIfPresent()
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    func application(_ sender: NSApplication, openFiles filenames: [String]) {
        if let first = filenames.first {
            setInput(URL(fileURLWithPath: first))
            sender.reply(toOpenOrPrint: .success)
        } else {
            sender.reply(toOpenOrPrint: .failure)
        }
    }

    func appLogo() -> NSImage? {
        let fm = FileManager.default
        let candidates = [
            resourcesURL.appendingPathComponent("AiRCWhisper.icns"),
            resourcesURL.appendingPathComponent("AiRCWhisper.png")
        ]
        for url in candidates where fm.fileExists(atPath: url.path) {
            return NSImage(contentsOf: url)
        }
        return nil
    }

    func styleButton(_ button: NSButton, role: ButtonRole = .secondary) {
        let enabled = button.isEnabled
        let font = NSFont.systemFont(ofSize: 13, weight: role == .primary ? .bold : .semibold)
        let fg: NSColor
        let bg: NSColor
        let border: NSColor

        switch role {
        case .primary:
            fg = enabled ? Theme.text : Theme.soft
            bg = enabled ? Theme.accent : Theme.cardAlt
            border = Theme.accent.withAlphaComponent(enabled ? 0.95 : 0.30)
        case .danger:
            fg = enabled ? Theme.text : Theme.soft
            bg = enabled ? NSColor(calibratedRed: 0.42, green: 0.18, blue: 0.23, alpha: 1.0) : Theme.cardAlt
            border = enabled ? NSColor(calibratedRed: 0.68, green: 0.30, blue: 0.38, alpha: 0.95) : Theme.border.withAlphaComponent(0.25)
        case .quiet:
            fg = enabled ? Theme.soft : Theme.soft.withAlphaComponent(0.72)
            bg = Theme.cardAlt.withAlphaComponent(enabled ? 0.88 : 0.54)
            border = Theme.border.withAlphaComponent(enabled ? 0.32 : 0.16)
        case .secondary:
            fg = enabled ? Theme.text : Theme.soft
            bg = Theme.cardAlt.blended(withFraction: enabled ? 0.12 : 0.02, of: Theme.accent) ?? Theme.cardAlt
            border = Theme.border.withAlphaComponent(enabled ? 0.54 : 0.24)
        }

        button.isBordered = false
        button.bezelStyle = .rounded
        button.font = font
        button.wantsLayer = true
        button.layer?.masksToBounds = true
        button.layer?.cornerRadius = 10
        button.layer?.borderWidth = 1
        button.layer?.backgroundColor = bg.cgColor
        button.layer?.borderColor = border.cgColor
        button.layer?.opacity = enabled ? 1.0 : 0.96
        button.attributedTitle = NSAttributedString(string: button.title, attributes: [
            .font: font,
            .foregroundColor: fg
        ])
    }

    func refreshButtonStyles() {
        styleButton(downloadButton, role: downloadButton.isEnabled ? .secondary : .quiet)
        styleButton(advancedButton, role: advancedVisible ? .secondary : .quiet)
        styleButton(runButton, role: .primary)
        styleButton(stopButton, role: .danger)
        styleButton(revealButton, role: revealButton.isEnabled ? .secondary : .quiet)
        styleButton(transcriptButton, role: transcriptButton.isEnabled ? .secondary : .quiet)
        styleButton(logWindowButton, role: .secondary)
    }

    func stylePopup(_ popup: NSPopUpButton) {
        popup.bezelStyle = .rounded
        popup.font = .systemFont(ofSize: 13, weight: .medium)
        popup.contentTintColor = Theme.text
    }

    func styleInput(_ field: NSTextField, placeholder: String) {
        field.placeholderString = placeholder
        field.wantsLayer = true
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.layer?.cornerRadius = 8
        field.layer?.backgroundColor = Theme.cardAlt.cgColor
        field.textColor = Theme.text
        field.font = .systemFont(ofSize: 13, weight: .medium)
    }

    func styleCheckbox(_ button: NSButton) {
        button.contentTintColor = .systemCyan
        button.font = .systemFont(ofSize: 13, weight: .medium)
    }

    func buildMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem(); main.addItem(appItem)
        let appMenu = NSMenu(title: AppName); appItem.submenu = appMenu
        appMenu.addItem(withTitle: "About \(AppName)", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Hide \(AppName)", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        let hideOthers = appMenu.addItem(withTitle: "Hide Others", action: #selector(NSApplication.hideOtherApplications(_:)), keyEquivalent: "h")
        hideOthers.keyEquivalentModifierMask = [.command, .option]
        appMenu.addItem(withTitle: "Show All", action: #selector(NSApplication.unhideAllApplications(_:)), keyEquivalent: "")
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "Quit \(AppName)", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")

        let fileItem = NSMenuItem(); main.addItem(fileItem)
        let fileMenu = NSMenu(title: "File"); fileItem.submenu = fileMenu
        fileMenu.addItem(withTitle: "Open…", action: #selector(chooseFile), keyEquivalent: "o")
        fileMenu.addItem(withTitle: "Transcribe", action: #selector(runTranscription), keyEquivalent: "r")
        let dl = fileMenu.addItem(withTitle: "Download Selected Model", action: #selector(downloadModel), keyEquivalent: "d")
        dl.keyEquivalentModifierMask = [.command, .shift]
        let reveal = fileMenu.addItem(withTitle: "Reveal Output", action: #selector(revealOutput), keyEquivalent: "e")
        reveal.keyEquivalentModifierMask = [.command, .shift]

        let windowItem = NSMenuItem(); main.addItem(windowItem)
        let windowMenu = NSMenu(title: "Window"); windowItem.submenu = windowMenu
        let openLog = windowMenu.addItem(withTitle: "Open Log Window", action: #selector(openLogWindow), keyEquivalent: "l")
        openLog.keyEquivalentModifierMask = [.command, .shift]
        windowMenu.addItem(withTitle: "Minimize", action: #selector(NSWindow.performMiniaturize(_:)), keyEquivalent: "m")
        windowMenu.addItem(withTitle: "Zoom", action: #selector(NSWindow.performZoom(_:)), keyEquivalent: "")
        NSApp.windowsMenu = windowMenu

        let helpItem = NSMenuItem(); main.addItem(helpItem)
        let helpMenu = NSMenu(title: "Help"); helpItem.submenu = helpMenu
        helpMenu.addItem(withTitle: "AiRC Whisper Help", action: #selector(showHelp), keyEquivalent: "?")
        NSApp.mainMenu = main
    }

    @objc func showHelp() {
        let alert = NSAlert(); alert.messageText = AppName
        alert.informativeText = "Drop in a file, choose a preset, optionally download a larger model, then click Transcribe. Media conversion uses native macOS AVFoundation, and Apple Silicon uses Metal automatically unless CPU only is enabled."
        alert.addButton(withTitle: "OK")
        alert.runModal()
    }

    func buildUI() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1080, height: 836), styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = AppName
        window.minSize = NSSize(width: 1080, height: 836)
        window.maxSize = NSSize(width: 1080, height: 836)
        window.center()
        window.backgroundColor = Theme.bg

        let root = NSView(frame: NSRect(x: 0, y: 0, width: 1080, height: 836))
        root.wantsLayer = true
        root.layer?.backgroundColor = Theme.bg.cgColor
        window.contentView = root

        let header = makeCard(NSRect(x: 24, y: 726, width: 1032, height: 86))
        if let logo = appLogo() {
            let logoView = NSImageView(frame: NSRect(x: 24, y: 19, width: 48, height: 48))
            logoView.image = logo
            logoView.imageScaling = .scaleProportionallyUpOrDown
            header.addSubview(logoView)
        }
        header.addSubview(makeLabel(AppName, NSRect(x: 88, y: 50, width: 360, height: 26), size: 24, weight: .bold))
        header.addSubview(makeWrappedLabel("Offline Apple Silicon transcription with native AVFoundation media conversion.", NSRect(x: 88, y: 14, width: 560, height: 32), size: 14, color: Theme.muted))
        header.addSubview(makeLabel("Apple Silicon • Metal default", NSRect(x: 762, y: 46, width: 240, height: 18), size: 13, weight: .semibold, color: Theme.accent, align: .right))
        header.addSubview(makeLabel("Bundled base.en • download larger models when needed", NSRect(x: 650, y: 24, width: 352, height: 16), size: 12, color: Theme.soft, align: .right))
        root.addSubview(header)

        let drop = DropView(frame: NSRect(x: 24, y: 588, width: 1032, height: 116))
        drop.onChoose = { [weak self] in self?.chooseFile() }
        drop.onDropFile = { [weak self] url in self?.setInput(url) }
        root.addSubview(drop)

        let selectedCard = makeCard(NSRect(x: 24, y: 538, width: 1032, height: 42))
        selectedCard.addSubview(makeLabel("Selected file", NSRect(x: 18, y: 13, width: 100, height: 16), size: 11, weight: .semibold, color: Theme.muted))
        filePathField.frame = NSRect(x: 126, y: 10, width: 880, height: 22)
        filePathField.isEditable = false
        filePathField.isBordered = false
        filePathField.drawsBackground = false
        filePathField.textColor = Theme.text
        filePathField.font = .systemFont(ofSize: 13, weight: .medium)
        filePathField.usesSingleLineMode = true
        filePathField.cell?.lineBreakMode = .byTruncatingMiddle
        filePathField.stringValue = ""
        selectedCard.addSubview(selectedHintLabel)
        selectedCard.addSubview(filePathField)
        root.addSubview(selectedCard)

        let settings = makeCard(NSRect(x: 24, y: 390, width: 1032, height: 136))
        settings.addSubview(makeLabel("Simple settings", NSRect(x: 18, y: 94, width: 220, height: 28), size: 20, weight: .bold))
        settings.addSubview(makeLabel("Balanced is recommended. Apple Silicon runs Metal automatically.", NSRect(x: 360, y: 98, width: 640, height: 18), size: 13, color: Theme.muted, align: .right))
        settings.addSubview(makeLabel("Preset", NSRect(x: 18, y: 72, width: 80, height: 16), size: 12, weight: .semibold, color: Theme.muted))
        settings.addSubview(makeLabel("Model", NSRect(x: 172, y: 72, width: 80, height: 16), size: 12, weight: .semibold, color: Theme.muted))
        settings.addSubview(makeLabel("Action", NSRect(x: 376, y: 72, width: 80, height: 16), size: 12, weight: .semibold, color: Theme.muted))
        settings.addSubview(languageTitleLabel)
        settings.addSubview(threadsTitleLabel)

        presetPopup.frame = NSRect(x: 18, y: 36, width: 140, height: 30)
        modelPopup.frame = NSRect(x: 172, y: 36, width: 190, height: 30)
        downloadButton.frame = NSRect(x: 376, y: 36, width: 150, height: 30)
        languageField.frame = NSRect(x: 548, y: 36, width: 140, height: 30)
        threadsField.frame = NSRect(x: 712, y: 36, width: 90, height: 30)
        stylePopup(presetPopup)
        stylePopup(modelPopup)
        styleInput(languageField, placeholder: "en or auto")
        styleInput(threadsField, placeholder: "Auto")
        presetPopup.addItems(withTitles: ["Fast", "Balanced", "Best", "Custom"])
        presetPopup.selectItem(withTitle: "Balanced")
        presetPopup.target = self
        presetPopup.action = #selector(presetChanged)
        modelPopup.addItems(withTitles: models.map { $0.name })
        if let idx = models.firstIndex(where: { $0.name == "base.en" }) { modelPopup.selectItem(at: idx) }
        modelPopup.target = self
        modelPopup.action = #selector(modelChanged)
        downloadButton.target = self
        downloadButton.action = #selector(downloadModel)
        styleButton(downloadButton, role: .quiet)
        [presetPopup, modelPopup, downloadButton, languageField, threadsField].forEach { settings.addSubview($0) }
        modelStatusLabel.frame = NSRect(x: 18, y: 10, width: 110, height: 18)
        modelDescriptionLabel.frame = NSRect(x: 140, y: 10, width: 500, height: 18)
        modelMetaLabel.frame = NSRect(x: 650, y: 10, width: 180, height: 18)
        [modelStatusLabel, modelDescriptionLabel, modelMetaLabel].forEach { settings.addSubview($0) }

        translateCheckbox.frame = NSRect(x: 18, y: 9, width: 190, height: 20)
        cpuOnlyCheckbox.frame = NSRect(x: 216, y: 9, width: 120, height: 20)
        keepWavCheckbox.frame = NSRect(x: 344, y: 9, width: 150, height: 20)
        advancedButton.frame = NSRect(x: 846, y: 6, width: 154, height: 28)
        translateCheckbox.target = self
        translateCheckbox.action = #selector(advancedControlChanged)
        cpuOnlyCheckbox.target = self
        cpuOnlyCheckbox.action = #selector(advancedControlChanged)
        keepWavCheckbox.target = self
        keepWavCheckbox.action = #selector(advancedControlChanged)
        advancedButton.target = self
        advancedButton.action = #selector(toggleAdvanced)
        styleCheckbox(translateCheckbox)
        styleCheckbox(cpuOnlyCheckbox)
        styleCheckbox(keepWavCheckbox)
        styleButton(advancedButton, role: .quiet)
        [translateCheckbox, cpuOnlyCheckbox, keepWavCheckbox, advancedButton].forEach { settings.addSubview($0) }
        settingsFooterLabel.isHidden = true
        settings.addSubview(settingsFooterLabel)
        root.addSubview(settings)

        let actions = makeCard(NSRect(x: 24, y: 332, width: 1032, height: 48))
        runButton.frame = NSRect(x: 118, y: 8, width: 132, height: 32)
        stopButton.frame = NSRect(x: 264, y: 8, width: 92, height: 32)
        revealButton.frame = NSRect(x: 370, y: 8, width: 148, height: 32)
        transcriptButton.frame = NSRect(x: 532, y: 8, width: 160, height: 32)
        logWindowButton.frame = NSRect(x: 706, y: 8, width: 172, height: 32)
        runButton.target = self
        runButton.action = #selector(runTranscription)
        runButton.keyEquivalent = "\r"
        stopButton.target = self
        stopButton.action = #selector(stopProcess)
        revealButton.target = self
        revealButton.action = #selector(revealOutput)
        transcriptButton.target = self
        transcriptButton.action = #selector(openTranscript)
        logWindowButton.target = self
        logWindowButton.action = #selector(openLogWindow)
        styleButton(runButton, role: .primary)
        styleButton(stopButton, role: .danger)
        styleButton(revealButton, role: .secondary)
        styleButton(transcriptButton, role: .quiet)
        styleButton(logWindowButton, role: .secondary)
        [runButton, stopButton, revealButton, transcriptButton, logWindowButton].forEach { actions.addSubview($0) }
        root.addSubview(actions)

        let progress = makeCard(NSRect(x: 24, y: 214, width: 516, height: 112))
        progressBar.minValue = 0
        progressBar.maxValue = 1
        progressBar.doubleValue = 0
        progressBar.isIndeterminate = false
        [statusHeadline, detailStatus, progressBar, stageLabel, elapsedLabel, etaLabel].forEach { progress.addSubview($0) }
        root.addSubview(progress)

        let stats = makeCard(NSRect(x: 556, y: 214, width: 500, height: 112))
        stats.addSubview(makeLabel("Stats", NSRect(x: 18, y: 84, width: 120, height: 22), size: 18, weight: .bold))
        [fileInfoLabel, inputLabel, modeLabel, outputLabel].forEach { stats.addSubview($0) }
        root.addSubview(stats)

        tabs.tabViewType = .topTabsBezelBorder
        tabs.addTabViewItem(makeTab(title: "Transcript", textView: transcriptView))
        tabs.addTabViewItem(makeTab(title: "SRT", textView: srtView))
        tabs.addTabViewItem(makeTab(title: "JSON", textView: jsonView))
        tabs.addTabViewItem(makeTab(title: "Log", textView: logView))
        [transcriptView, srtView, jsonView, logView, logView2].forEach(configureTextView)
        root.addSubview(tabs)

        updateRunButtons(running: false)
        setModeLabel()
        refreshButtonStyles()
        window.makeKeyAndOrderFront(nil)
    }

    func makeTab(title: String, textView: NSTextView) -> NSTabViewItem {
        let scroll = NSScrollView(frame: tabs.bounds)
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.documentView = textView
        let item = NSTabViewItem(identifier: title)
        item.label = title
        item.view = scroll
        return item
    }

    func configureTextView(_ tv: NSTextView) {
        tv.isEditable = false
        tv.isSelectable = true
        tv.backgroundColor = Theme.cardAlt
        tv.textColor = Theme.text
        tv.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
    }

    func selectedModel() -> ModelOption {
        let name = modelPopup.selectedItem?.title ?? "base.en"
        return models.first(where: { $0.name == name }) ?? models[1]
    }

    func modelPaths(for name: String) -> [String] {
        [runtimeModelDir.appendingPathComponent("ggml-\(name).bin").path, downloadedModelDir.appendingPathComponent("ggml-\(name).bin").path, fetcherModelDir.appendingPathComponent("ggml-\(name).bin").path]
    }

    func modelStatus(for name: String) -> String {
        let fm = FileManager.default
        if fm.fileExists(atPath: runtimeModelDir.appendingPathComponent("ggml-\(name).bin").path) { return "Bundled" }
        if modelPaths(for: name).contains(where: { fm.fileExists(atPath: $0) }) { return "Downloaded" }
        return "Not downloaded"
    }

    func refreshModelUI() {
        let m = selectedModel()
        let status = modelStatus(for: m.name)
        modelStatusLabel.stringValue = status
        modelDescriptionLabel.stringValue = m.detail
        modelMetaLabel.stringValue = "\(m.name) • \(m.size)"
        downloadButton.title = status == "Not downloaded" ? "Download Model" : (status == "Downloaded" ? "Model Ready" : "Bundled Model")
        downloadButton.isEnabled = process == nil && status == "Not downloaded"
        modelStatusLabel.textColor = status == "Bundled" ? Theme.success : (status == "Downloaded" ? Theme.accent : Theme.muted)
        refreshRuntimeSummary()
        refreshButtonStyles()
    }

    func applyAdvancedVisibility() {
        let show = advancedVisible
        languageField.isHidden = !show
        threadsField.isHidden = !show
        languageTitleLabel.isHidden = !show
        threadsTitleLabel.isHidden = !show
        modelStatusLabel.isHidden = show
        modelDescriptionLabel.isHidden = show
        modelMetaLabel.isHidden = show
        translateCheckbox.isHidden = !show
        cpuOnlyCheckbox.isHidden = !show
        keepWavCheckbox.isHidden = !show
        advancedButton.title = show ? "Hide Advanced" : "Show Advanced"
        if !show {
            languageField.stringValue = ""
            threadsField.stringValue = ""
            translateCheckbox.state = .off
            cpuOnlyCheckbox.state = .off
            keepWavCheckbox.state = .off
        }
        refreshButtonStyles()
    }

    func refreshRuntimeSummary() {
        let runtime = cpuOnlyCheckbox.state == .on ? "CPU only" : "Metal default"
        let m = selectedModel()
        let status = modelStatus(for: m.name).lowercased()
        modeLabel.stringValue = "Runtime: \(runtime) • \(m.name) \(status)"
    }

    func setModeLabel() {
        refreshRuntimeSummary()
    }

    func setInput(_ url: URL) {
        selectedFileURL = url
        selectedHintLabel.isHidden = true
        filePathField.stringValue = url.path
        let attrs = try? FileManager.default.attributesOfItem(atPath: url.path)
        let bytes = (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        let size = ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
        fileInfoLabel.stringValue = "File: \(url.lastPathComponent) • \(size)"
        let ext = url.pathExtension.isEmpty ? "MEDIA" : url.pathExtension.uppercased()
        inputLabel.stringValue = "Input: \(ext) • native AVFoundation conversion"
        outputBase = url.deletingPathExtension().path + "_transcript"
        let baseName = URL(fileURLWithPath: outputBase!).lastPathComponent
        outputLabel.stringValue = "Exports: \(baseName).txt / .srt / .vtt / .json"
        statusHeadline.stringValue = "Ready"
        detailStatus.stringValue = "Ready to transcribe \(url.lastPathComponent)."
        revealButton.isEnabled = true
        loadPreviewIfPresent()
        refreshButtonStyles()
    }

    func appendLog(_ text: String) {
        let attr = NSAttributedString(string: text, attributes: [
            .foregroundColor: Theme.text,
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        ])
        logView.textStorage?.append(attr)
        logView.scrollToEndOfDocument(nil)
        logView2.textStorage?.append(attr)
        logView2.scrollToEndOfDocument(nil)
    }

    func startTimer() {
        startedAt = Date()
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self, let startedAt = self.startedAt else { return }
            let sec = Int(Date().timeIntervalSince(startedAt))
            self.elapsedLabel.stringValue = "Elapsed: \(sec)s"
            let p = self.progressBar.doubleValue
            if p > 0.05 && p < 0.99 {
                let total = max(1, Int(Double(sec) / max(p, 0.01)))
                let eta = max(0, total - sec)
                self.etaLabel.stringValue = eta > 0 ? "ETA: ~\(eta)s" : "ETA: <1s"
            } else {
                self.etaLabel.stringValue = "ETA: —"
            }
        }
        pulseTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            guard let self, self.process != nil else { return }
            if self.lastProgress >= 0.72 && self.lastProgress < 0.95 {
                self.lastProgress = min(0.95, self.lastProgress + 0.01)
                self.progressBar.doubleValue = self.lastProgress
            }
        }
    }

    func stopTimer() {
        timer?.invalidate(); timer = nil
        pulseTimer?.invalidate(); pulseTimer = nil
    }

    func loadPreviewIfPresent() {
        guard let base = outputBase else {
            transcriptView.string = "Drop a file above or click Choose File to prepare an offline transcription run.\n\nThe bundled base.en model is ready immediately, and larger models can be downloaded on demand."
            srtView.string = "SRT subtitles appear here after the first successful transcription."
            jsonView.string = "The JSON export appears here after the first successful transcription."
            transcriptButton.isEnabled = false
            refreshButtonStyles()
            return
        }
        transcriptView.string = (try? String(contentsOf: URL(fileURLWithPath: base + ".txt"), encoding: .utf8)) ?? "No transcript yet."
        srtView.string = (try? String(contentsOf: URL(fileURLWithPath: base + ".srt"), encoding: .utf8)) ?? "No SRT yet."
        jsonView.string = (try? String(contentsOf: URL(fileURLWithPath: base + ".json"), encoding: .utf8)) ?? "No JSON yet."
        transcriptButton.isEnabled = FileManager.default.fileExists(atPath: base + ".txt")
        refreshButtonStyles()
    }

    func handleAppLine(_ line: String) {
        guard line.hasPrefix("[APP] ") else { return }
        let payload = String(line.dropFirst(6))
        if payload.hasPrefix("PROGRESS "), let d = Double(payload.dropFirst(9)) {
            lastProgress = d
            progressBar.doubleValue = d
        } else if payload.hasPrefix("STATUS ") {
            let s = String(payload.dropFirst(7))
            statusHeadline.stringValue = s
            detailStatus.stringValue = s
        } else if payload.hasPrefix("STAGE ") {
            stageLabel.stringValue = "Stage: \(String(payload.dropFirst(6)))"
        } else if payload.hasPrefix("OUTPUT ") {
            let out = String(payload.dropFirst(7))
            outputLabel.stringValue = "Exports: \(URL(fileURLWithPath: out).lastPathComponent).txt / .srt / .vtt / .json"
        } else if payload == "DONE" {
            progressBar.doubleValue = 1.0
            statusHeadline.stringValue = currentMode == .download ? "Model Ready" : "Complete"
        }
    }

    func updateRunButtons(running: Bool) {
        runButton.isEnabled = !running
        stopButton.isEnabled = running
        presetPopup.isEnabled = !running
        modelPopup.isEnabled = !running
        downloadButton.isEnabled = !running && modelStatus(for: selectedModel().name) != "Bundled"
        revealButton.isEnabled = outputBase != nil
        refreshButtonStyles()
    }

    func runShell(args: [String], mode: RunMode) {
        currentMode = mode
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/bin/bash")
        proc.arguments = [scriptURL.path] + args
        proc.currentDirectoryURL = resourcesURL
        var env = ProcessInfo.processInfo.environment; env["TERM"] = "dumb"; proc.environment = env
        let pipe = Pipe(); proc.standardOutput = pipe; proc.standardError = pipe
        pipe.fileHandleForReading.readabilityHandler = { [weak self] h in
            let data = h.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            DispatchQueue.main.async {
                self?.appendLog(text)
                text.split(whereSeparator: \.isNewline).forEach { self?.handleAppLine(String($0)) }
            }
        }
        proc.terminationHandler = { [weak self] p in
            DispatchQueue.main.async {
                pipe.fileHandleForReading.readabilityHandler = nil
                self?.process = nil
                self?.stopTimer()
                self?.refreshModelUI()
                self?.loadPreviewIfPresent()
                self?.updateRunButtons(running: false)
                if p.terminationStatus == 0 {
                    if mode == .download {
                        self?.statusHeadline.stringValue = "Model Ready"
                        self?.detailStatus.stringValue = "\(self?.selectedModel().name ?? "Model") is downloaded and ready to use."
                        self?.progressBar.doubleValue = 1.0
                    } else {
                        self?.statusHeadline.stringValue = "Complete"
                        self?.detailStatus.stringValue = "Transcription finished successfully."
                        self?.progressBar.doubleValue = 1.0
                        self?.loadPreviewIfPresent()
                    }
                } else if self?.statusHeadline.stringValue != "Stopped" {
                    self?.statusHeadline.stringValue = "Exited with code \(p.terminationStatus)"
                    self?.detailStatus.stringValue = "Check the live log for details."
                }
            }
        }
        do {
            try proc.run(); process = proc; updateRunButtons(running: true)
        } catch {
            statusHeadline.stringValue = "Failed to start"
            detailStatus.stringValue = error.localizedDescription
            updateRunButtons(running: false)
        }
    }

    @objc func chooseFile() {
        let panel = NSOpenPanel(); panel.canChooseFiles = true; panel.canChooseDirectories = false; panel.allowsMultipleSelection = false
        panel.begin { [weak self] response in guard response == .OK, let url = panel.url else { return }; self?.setInput(url) }
    }

    @objc func presetChanged() {
        switch presetPopup.selectedItem?.title ?? "Balanced" {
        case "Fast": selectModel(named: "tiny.en")
        case "Balanced": selectModel(named: "base.en")
        case "Best": selectModel(named: "small.en")
        default: break
        }
    }

    func selectModel(named name: String) {
        if let idx = models.firstIndex(where: { $0.name == name }) {
            modelPopup.selectItem(at: idx)
            refreshModelUI()
        }
    }

    @objc func modelChanged() {
        presetPopup.selectItem(withTitle: selectedModel().preset)
        refreshModelUI()
    }

    @objc func toggleAdvanced() {
        advancedVisible.toggle()
        applyAdvancedVisibility()
        setModeLabel()
    }

    @objc func advancedControlChanged() {
        setModeLabel()
        refreshButtonStyles()
    }

    @objc func downloadModel() {
        guard process == nil else { NSSound.beep(); return }
        progressBar.doubleValue = 0.05
        lastProgress = 0.05
        stageLabel.stringValue = "Stage: model"
        statusHeadline.stringValue = "Downloading model"
        detailStatus.stringValue = "Preparing \(selectedModel().name)."
        appendLog("\n=== Downloading model \(selectedModel().name) ===\n")
        startTimer()
        runShell(args: ["--download-only", "-m", selectedModel().name], mode: .download)
    }

    @objc func runTranscription() {
        guard process == nil else { NSSound.beep(); return }
        guard let input = selectedFileURL else {
            NSSound.beep()
            statusHeadline.stringValue = "Choose a file first"
            detailStatus.stringValue = "Drop a video or audio file into the app, or click Choose File."
            return
        }
        appendLog("\n=== Running transcription for \(input.lastPathComponent) with \(selectedModel().name) ===\n")
        progressBar.doubleValue = 0.02
        lastProgress = 0.02
        stageLabel.stringValue = "Stage: prepare"
        statusHeadline.stringValue = "Preparing"
        detailStatus.stringValue = "Preparing native media conversion and model."
        startTimer()
        var args = ["-f", input.path, "-m", selectedModel().name]
        if let out = outputBase { args += ["-o", out] }
        let lang = languageField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let threads = threadsField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if !lang.isEmpty { args += ["-l", lang] }
        if !threads.isEmpty { args += ["-t", threads] }
        if translateCheckbox.state == .on { args.append("--translate") }
        if cpuOnlyCheckbox.state == .on { args.append("--cpu-only") }
        if keepWavCheckbox.state == .on { args.append("--keep-wav") }
        runShell(args: args, mode: .transcribe)
    }

    @objc func stopProcess() {
        process?.terminate()
        process = nil
        stopTimer()
        statusHeadline.stringValue = "Stopped"
        detailStatus.stringValue = "Current operation was cancelled."
        updateRunButtons(running: false)
    }

    @objc func revealOutput() {
        guard let base = outputBase else { NSSound.beep(); return }
        NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: base + ".txt")])
    }

    @objc func openTranscript() {
        guard let base = outputBase else { NSSound.beep(); return }
        NSWorkspace.shared.open(URL(fileURLWithPath: base + ".txt"))
    }

    @objc func openLogWindow() {
        if let logWindow {
            logWindow.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let w = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 900, height: 560), styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: false)
        w.title = "AiRC Whisper Log"
        w.backgroundColor = Theme.bg
        let scroll = NSScrollView(frame: w.contentView!.bounds)
        scroll.autoresizingMask = [.width, .height]
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = false
        scroll.documentView = logView2
        w.contentView = scroll
        logWindow = w
        w.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.regular)
app.run()
