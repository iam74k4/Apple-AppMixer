import AppKit
import AVFoundation
import ScreenCaptureKit
import SwiftUI

// App Store のアプリプレビュー（1920×1080・30fps）を撮る。使い方は render.sh と README.md。
//   preview <背景.png> <出力.mp4> [秒]

/// 撮影の舞台。共通の背景の上に、アプリの画面（ContentView）をそのまま置く。
/// 960×540pt の窓を 2 倍の画面で撮ると、1920×1080 になる。
struct Stage: View {
    static let size = CGSize(width: 960, height: 540)
    /// メニューバーのアイコンの下（marketing/demo/video.js と同じ位置。1440 の絵を 960 に縮めた値）。
    static let panel = CGPoint(x: 502.5, y: 27)

    let backdrop: NSImage
    @ObservedObject var model: MixerModel
    @ObservedObject var clock: Clock
    @ObservedObject var pointer = ScriptedPointer.shared

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(nsImage: backdrop).resizable().frame(width: 960, height: 600)
            ContentView(model: model)
                // 行が増減するときのアニメーションは切る。途中のコマで棒と名前の位置がずれ、ちらついて見える。
                .transaction { $0.disablesAnimations = true }
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(.white.opacity(0.16), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.45), radius: 16, y: 8)
                .offset(x: Self.panel.x, y: Self.panel.y)
            trackpad
            ring(at: pointer.position, from: 9, to: 40, color: .white)
            arrow.offset(x: pointer.position.x - 1, y: pointer.position.y - 1)
        }
        .frame(width: Self.size.width, height: Self.size.height, alignment: .topLeading)
        .clipped()
    }

    private var pressed: Bool {
        Script.presses.contains { $0.contains(clock.time) } || click != nil
    }

    /// 押した瞬間からの進み（0...1）。
    private var click: Double? {
        Script.clicks.first { (0..<0.4).contains(clock.time - $0) }.map { (clock.time - $0) / 0.4 }
    }

    @ViewBuilder
    private func ring(at p: CGPoint, from: Double, to: Double, color: Color) -> some View {
        if let click {
            let d = from + (to - from) * click
            Circle().strokeBorder(color, lineWidth: 1.7).frame(width: d, height: d)
                .opacity(0.9 * (1 - click)).offset(x: p.x - d / 2, y: p.y - d / 2)
        }
    }

    private var arrow: some View {
        Path { p in
            p.addLines([(1.5, 1.5), (1.5, 23), (6.6, 18.2), (10, 26.8), (13.4, 25.4), (10, 17), (17, 17)].map { CGPoint(x: $0.0, y: $0.1) })
            p.closeSubpath()
        }
        .applying(.init(scaleX: 0.87, y: 0.87))
        .fill(.black)
        .stroke(.white, style: .init(lineWidth: 1.4, lineJoin: .round))
        .shadow(color: .black.opacity(0.45), radius: 1.5, y: 1)
    }

    /// 右下のトラックパッドの図。位置と大きさは全アプリ共通（1440 の絵で 320×213・右から 37・下から 34）。
    private var trackpad: some View {
        let k = 2.0 / 3.0
        let size = CGSize(width: 320 * k, height: 213 * k)
        let p = CGPoint(x: (14 + min(1, max(0, (pointer.position.x / k - 560) / 860)) * 292) * k,
                        y: (14 + min(1, max(0, pointer.position.y / k / 720)) * 185) * k)
        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 22 * k, style: .continuous).fill(.white.opacity(0.07))
            RoundedRectangle(cornerRadius: 22 * k, style: .continuous).strokeBorder(.white.opacity(0.22), lineWidth: 1.3 * k)
            ring(at: p, from: 13, to: 36, color: Color(red: 0.19, green: 0.82, blue: 0.345))
            if Script.touches.contains(where: { $0.contains(clock.time) }) {
                Circle().fill(pressed ? Color(red: 0.19, green: 0.82, blue: 0.345) : .white)
                    .overlay(Circle().strokeBorder(Color(red: 0.19, green: 0.82, blue: 0.345), lineWidth: 3.4 * k))
                    .frame(width: 25 * k, height: 25 * k)
                    .offset(x: p.x - 12.5 * k, y: p.y - 12.5 * k)
            }
        }
        .frame(width: size.width, height: size.height)
        .offset(x: Self.size.width - 37 * k - size.width, y: Self.size.height - 34 * k - size.height)
    }
}

@MainActor
final class Clock: ObservableObject {
    @Published var time = 0.0
}

/// 手前に来ない窓。鍵の窓のつもりで描かせる（鍵でない窓では、スライダーの色が抜ける）。
final class StageWindow: NSWindow {
    override var isKeyWindow: Bool { true }
    override var isMainWindow: Bool { true }
    override var canBecomeKey: Bool { false }
}

/// 窓の収録を 30fps に揃えて MP4 に書く。音声は無音のステレオ（アプリプレビューは音声の入れ物が要る）。
final class Recorder: NSObject, SCStreamOutput, @unchecked Sendable {
    static let fps = 30
    private let writer: AVAssetWriter
    private let video: AVAssetWriterInput
    private let audio: AVAssetWriterInput
    private let adaptor: AVAssetWriterInputPixelBufferAdaptor
    private let context = CIContext(options: [.workingColorSpace: NSNull()])
    private var started: Double?
    private var last: CVPixelBuffer?
    private var held: [Double: CIImage] = [:]
    private var frame = 0
    private let total: Int
    private let onStart: () -> Void
    private let onEnd: () -> Void

    init(url: URL, seconds: Double, onStart: @escaping () -> Void, onEnd: @escaping () -> Void) throws {
        try? FileManager.default.removeItem(at: url)
        writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        writer.shouldOptimizeForNetworkUse = true
        video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: 1920, AVVideoHeightKey: 1080,
            AVVideoColorPropertiesKey: [
                AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2,
                AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2,
                AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2,
            ],
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 11_000_000, AVVideoExpectedSourceFrameRateKey: Self.fps,
                AVVideoMaxKeyFrameIntervalKey: Self.fps, AVVideoProfileLevelKey: AVVideoProfileLevelH264High40,
            ],
        ])
        audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 48000, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 256_000,
        ])
        video.expectsMediaDataInRealTime = true
        audio.expectsMediaDataInRealTime = true
        adaptor = .init(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: 1920, kCVPixelBufferHeightKey as String: 1080,
        ])
        total = Int((seconds * Double(Self.fps)).rounded())
        self.onStart = onStart
        self.onEnd = onEnd
        super.init()
        writer.add(video)
        writer.add(audio)
        guard writer.startWriting() else { throw writer.error! }
        writer.startSession(atSourceTime: .zero)
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sample: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, let buffer = sample.imageBuffer, frame < total else { return }
        let now = sample.presentationTimeStamp.seconds
        guard let started else {
            self.started = now
            last = buffer
            DispatchQueue.main.async(execute: onStart)
            return
        }
        while frame < total, Double(frame) / Double(Self.fps) < now - started, let last {
            append(last)
        }
        last = buffer
        if frame >= total {
            DispatchQueue.main.async(execute: onEnd)
        }
    }

    private func append(_ buffer: CVPixelBuffer) {
        let t = Double(frame) / Double(Self.fps)
        while !video.isReadyForMoreMediaData || !audio.isReadyForMoreMediaData { usleep(500) }
        adaptor.append(dissolved(buffer, at: t), withPresentationTime: CMTime(value: Int64(frame), timescale: Int32(Self.fps)))
        audio.append(silence(at: frame))
        frame += 1
    }

    /// 場面の切り替わりの前のコマを取っておき、そのあと 0.3 秒かけて重ねる。
    private func dissolved(_ buffer: CVPixelBuffer, at t: Double) -> CVPixelBuffer {
        for cut in Script.dissolves {
            if (cut - 0.1..<cut).contains(t) { held[cut] = CIImage(cvPixelBuffer: copy(CIImage(cvPixelBuffer: buffer), like: buffer)) }
            if (cut..<cut + 0.3).contains(t), let before = held[cut] {
                let mixed = before.applyingFilter("CIDissolveTransition", parameters: [
                    kCIInputTargetImageKey: CIImage(cvPixelBuffer: buffer), kCIInputTimeKey: (t - cut) / 0.3,
                ])
                return copy(mixed, like: buffer)
            }
        }
        return buffer
    }

    private func copy(_ image: CIImage, like source: CVPixelBuffer) -> CVPixelBuffer {
        var out: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, adaptor.pixelBufferPool!, &out)
        context.render(image, to: out!)
        // 色の印を写す。無いと、重ねたコマだけ明るさがずれる。
        CVBufferPropagateAttachments(source, out!)
        return out!
    }

    private func silence(at frame: Int) -> CMSampleBuffer {
        let count = 48000 / Self.fps
        var format = AudioStreamBasicDescription(
            mSampleRate: 48000, mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked,
            mBytesPerPacket: 4, mFramesPerPacket: 1, mBytesPerFrame: 4, mChannelsPerFrame: 2, mBitsPerChannel: 16, mReserved: 0)
        var description: CMAudioFormatDescription?
        CMAudioFormatDescriptionCreate(allocator: nil, asbd: &format, layoutSize: 0, layout: nil, magicCookieSize: 0,
                                       magicCookie: nil, extensions: nil, formatDescriptionOut: &description)
        var block: CMBlockBuffer?
        CMBlockBufferCreateWithMemoryBlock(allocator: nil, memoryBlock: nil, blockLength: count * 4, blockAllocator: nil,
                                           customBlockSource: nil, offsetToData: 0, dataLength: count * 4,
                                           flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block)
        CMBlockBufferFillDataBytes(with: 0, blockBuffer: block!, offsetIntoDestination: 0, dataLength: count * 4)
        var sample: CMSampleBuffer?
        CMAudioSampleBufferCreateReadyWithPacketDescriptions(
            allocator: nil, dataBuffer: block!, formatDescription: description!, sampleCount: count,
            presentationTimeStamp: CMTime(value: Int64(frame * count), timescale: 48000), packetDescriptions: nil, sampleBufferOut: &sample)
        return sample!
    }

    func finish() async throws {
        video.markAsFinished()
        audio.markAsFinished()
        await writer.finishWriting()
        if let error = writer.error { throw error }
    }
}

@MainActor
final class Director: NSObject, NSApplicationDelegate {
    private let model = MixerModel()
    private let clock = Clock()
    private var window: NSWindow!
    private var timer: Timer?
    private var stream: SCStream?
    private var recorder: Recorder?
    private var activity: NSObjectProtocol?

    func applicationDidFinishLaunching(_ notification: Notification) {
        activity = ProcessInfo.processInfo.beginActivity(options: [.userInitiated, .latencyCritical], reason: "preview")
        let arguments = CommandLine.arguments
        guard arguments.count >= 3, let backdrop = NSImage(contentsOfFile: arguments[1]) else {
            fail("使い方: preview <背景.png> <出力.mp4> [秒]")
        }
        guard let screen = NSScreen.screens.first, screen.backingScaleFactor == 2 else { fail("2 倍の画面が要ります") }
        NSApp.appearance = NSAppearance(named: .darkAqua)
        let seconds = arguments.dropFirst(3).first.flatMap(Double.init) ?? Script.duration
        tick(0)

        window = StageWindow(contentRect: .init(origin: .init(x: screen.frame.minX + 80, y: screen.frame.minY + 120), size: Stage.size),
                             styleMask: .borderless, backing: .buffered, defer: false)
        window.contentView = NSHostingView(rootView: Stage(backdrop: backdrop, model: model, clock: clock)
            .environment(\.controlActiveState, .key))
        // ほかの窓の後ろに置き、クリックも受けない。窓だけを撮るので、隠れていても写る。
        window.level = NSWindow.Level(rawValue: NSWindow.Level.normal.rawValue - 1)
        window.ignoresMouseEvents = true
        window.orderFrontRegardless()

        Task {
            do { try await record(to: URL(fileURLWithPath: arguments[2]), seconds: seconds) } catch { fail("収録に失敗: \(error)") }
        }
    }

    private func tick(_ t: Double) {
        clock.time = t
        Script.apply(t, to: model)
        ScriptedPointer.shared.position = Script.pointer(t, rows: ScriptedPointer.shared.sortedRows)
    }

    private func record(to url: URL, seconds: Double) async throws {
        try await Task.sleep(for: .seconds(1))
        let content = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: false)
        guard let target = content.windows.first(where: { $0.windowID == CGWindowID(window.windowNumber) }) else {
            fail("自分の窓が見つかりません")
        }
        let configuration = SCStreamConfiguration()
        configuration.width = 1920
        configuration.height = 1080
        configuration.minimumFrameInterval = CMTime(value: 1, timescale: 60)
        configuration.pixelFormat = kCVPixelFormatType_32BGRA
        configuration.colorSpaceName = CGColorSpace.sRGB
        configuration.showsCursor = false
        configuration.ignoreShadowsSingleWindow = true
        configuration.queueDepth = 8
        let recorder = try Recorder(url: url, seconds: seconds, onStart: { [weak self] in
            MainActor.assumeIsolated { self?.play() }
        }, onEnd: { [weak self] in
            MainActor.assumeIsolated { self?.end() }
        })
        self.recorder = recorder
        let stream = SCStream(filter: SCContentFilter(desktopIndependentWindow: target), configuration: configuration, delegate: nil)
        try stream.addStreamOutput(recorder, type: .screen, sampleHandlerQueue: DispatchQueue(label: "recorder"))
        try await stream.startCapture()
        self.stream = stream
    }

    private func play() {
        let start = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick(CACurrentMediaTime() - start) }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func end() {
        guard let stream, let recorder else { return }
        self.stream = nil
        Task {
            try? await stream.stopCapture()
            do { try await recorder.finish() } catch { fail("書き出しに失敗: \(error)") }
            exit(0)
        }
    }

    private func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("error: \(message)\n".utf8))
        exit(1)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let director = MainActor.assumeIsolated { Director() }
app.delegate = director
app.run()
