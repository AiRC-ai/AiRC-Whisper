import AVFoundation
import Foundation

enum MediaConvertError: LocalizedError {
    case usage
    case noAudioTrack
    case readerSetupFailed
    case writerSetupFailed
    case readerFailed(String)
    case writerFailed(String)
    case outputMissing

    var errorDescription: String? {
        switch self {
        case .usage:
            return "Usage: airc-media-convert <input media> <output wav>"
        case .noAudioTrack:
            return "Input file does not contain an audio track."
        case .readerSetupFailed:
            return "Could not configure the AVAssetReader pipeline."
        case .writerSetupFailed:
            return "Could not configure the AVAssetWriter pipeline."
        case let .readerFailed(message):
            return "AVFoundation reader failed: \(message)"
        case let .writerFailed(message):
            return "AVFoundation writer failed: \(message)"
        case .outputMissing:
            return "Conversion finished without creating the WAV output."
        }
    }
}

@main
enum AiRCMediaConvert {
    static func main() {
        do {
            try run()
        } catch {
            let message = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            FileHandle.standardError.write(Data("Conversion failed: \(message)\n".utf8))
            exit(1)
        }
    }

    private static func run() throws {
        let args = Array(CommandLine.arguments.dropFirst())
        guard args.count == 2 else {
            throw MediaConvertError.usage
        }

        let inputURL = URL(fileURLWithPath: args[0]).standardizedFileURL
        let outputURL = URL(fileURLWithPath: args[1]).standardizedFileURL
        try FileManager.default.createDirectory(
            at: outputURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        if FileManager.default.fileExists(atPath: outputURL.path) {
            try FileManager.default.removeItem(at: outputURL)
        }

        try convert(inputURL: inputURL, outputURL: outputURL)

        guard FileManager.default.fileExists(atPath: outputURL.path) else {
            throw MediaConvertError.outputMissing
        }
    }

    private static func convert(inputURL: URL, outputURL: URL) throws {
        let asset = AVURLAsset(url: inputURL)
        let tracks = try loadAudioTracks(from: asset)
        guard let track = tracks.first else {
            throw MediaConvertError.noAudioTrack
        }

        let reader = try AVAssetReader(asset: asset)
        let readerSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]
        let readerOutput = AVAssetReaderTrackOutput(track: track, outputSettings: readerSettings)
        readerOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(readerOutput) else {
            throw MediaConvertError.readerSetupFailed
        }
        reader.add(readerOutput)

        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .wav)
        let writerSettings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: 16_000,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false
        ]
        let writerInput = AVAssetWriterInput(mediaType: .audio, outputSettings: writerSettings)
        writerInput.expectsMediaDataInRealTime = false
        guard writer.canAdd(writerInput) else {
            throw MediaConvertError.writerSetupFailed
        }
        writer.add(writerInput)

        guard writer.startWriting() else {
            throw MediaConvertError.writerFailed(writer.error?.localizedDescription ?? "startWriting() returned false")
        }
        guard reader.startReading() else {
            throw MediaConvertError.readerFailed(reader.error?.localizedDescription ?? "startReading() returned false")
        }

        writer.startSession(atSourceTime: .zero)

        let queue = DispatchQueue(label: "ai.airc.whisper.media-convert")
        let group = DispatchGroup()
        let state = LockedState()
        group.enter()

        writerInput.requestMediaDataWhenReady(on: queue) {
            while writerInput.isReadyForMoreMediaData {
                if state.finished {
                    return
                }

                guard let sampleBuffer = readerOutput.copyNextSampleBuffer() else {
                    writerInput.markAsFinished()
                    state.finished = true
                    group.leave()
                    return
                }

                if !writerInput.append(sampleBuffer) {
                    state.error = writer.error ?? reader.error ?? MediaConvertError.writerFailed("append(_:) returned false")
                    writerInput.markAsFinished()
                    state.finished = true
                    group.leave()
                    return
                }
            }
        }

        group.wait()

        if let error = state.error {
            throw error
        }
        if reader.status == .failed {
            throw MediaConvertError.readerFailed(reader.error?.localizedDescription ?? "Reader ended in a failed state.")
        }
        if reader.status == .cancelled {
            throw MediaConvertError.readerFailed("Reader was cancelled.")
        }

        let semaphore = DispatchSemaphore(value: 0)
        var writerError: Error?
        writer.finishWriting {
            if writer.status == .failed {
                writerError = writer.error ?? MediaConvertError.writerFailed("Writer ended in a failed state.")
            }
            semaphore.signal()
        }
        semaphore.wait()

        if let writerError {
            throw writerError
        }
    }
}

private final class LockedState: @unchecked Sendable {
    private let lock = NSLock()
    private var _finished = false
    private var _error: Error?

    var finished: Bool {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _finished
        }
        set {
            lock.lock()
            _finished = newValue
            lock.unlock()
        }
    }

    var error: Error? {
        get {
            lock.lock()
            defer { lock.unlock() }
            return _error
        }
        set {
            lock.lock()
            _error = newValue
            lock.unlock()
        }
    }
}

private func loadAudioTracks(from asset: AVURLAsset) throws -> [AVAssetTrack] {
    let semaphore = DispatchSemaphore(value: 0)
    asset.loadValuesAsynchronously(forKeys: ["tracks"]) {
        semaphore.signal()
    }
    semaphore.wait()

    var error: NSError?
    let status = asset.statusOfValue(forKey: "tracks", error: &error)
    guard status == .loaded else {
        throw MediaConvertError.readerFailed(error?.localizedDescription ?? "Could not load media tracks.")
    }

    return asset.tracks(withMediaType: .audio)
}
