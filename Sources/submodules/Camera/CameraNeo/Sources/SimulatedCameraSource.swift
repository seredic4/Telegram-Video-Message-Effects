#if targetEnvironment(simulator)
import Foundation
import UIKit
import AVFoundation
import CoreMedia
import CoreVideo
import SwiftSignalKit

/// The simulator has no camera: round videos are recorded there from a looped video file, or from a drawn face without
/// one. The file is named by the `ROUND_VIDEO_SOURCE` environment variable (`SIMCTL_CHILD_ROUND_VIDEO_SOURCE` for
/// `simctl launch`) or by the `roundVideoSource` user default. A file with the extension `live` holds the frames of the
/// computer's camera, put there by a helper app; the drawn face stands in until they come.
final class SimulatedCameraSource {
    private static let frameRate: Int32 = 30
    private static let audioSampleRate: Double = 44100.0

    /// The file is read and the face drawn here: on the recorder's own queue a slow simulator would starve it.
    private let queue = DispatchQueue(label: "Camera.SimulatedSource", qos: .userInitiated)
    private let outputQueue: DispatchQueue
    private let framesInFlight = Atomic<Int>(value: 0)
    private let videoOutput: (CMSampleBuffer) -> Void
    private let audioOutput: (CMSampleBuffer) -> Void
    private let fileUrl: URL?
    private let liveFeed: LiveCameraFeed?

    private var timer: DispatchSourceTimer?
    private var reader: AVAssetReader?
    private var videoTrackOutput: AVAssetReaderOutput?
    private var audioTrackOutput: AVAssetReaderOutput?
    private var pendingAudio: [CMSampleBuffer] = []
    private let nextPlayback = Atomic<Playback?>(value: nil)
    private var loopStartTime: CMTime = .zero
    private var sourceStartTime: CMTime?
    private var pendingVideo: CMSampleBuffer?
    private var lastVideo: CMSampleBuffer?
    private var lastHeldFrameTime = 0.0
    /// Where the next run through the file starts: right after the last frame of this one.
    private var nextLoopStartTime: CMTime?
    private var lastFrameEndTime: CMTime = .zero
    /// How far into the file the picture stands still.
    private var heldElapsed: CMTime?
    private var syntheticFrameIndex = 0
    private var tickCount = 0
    private var syntheticAudioTime: CMTime?
    private let syntheticFaceValue = Atomic<RoundVideoFace?>(value: nil)

    /// The drawn face's eyes, which need no tracking. Nil with a video file.
    var syntheticFace: RoundVideoFace? {
        return self.syntheticFaceValue.with { $0 }
    }

    /// Both outputs are called on `queue`.
    init(queue: DispatchQueue, videoOutput: @escaping (CMSampleBuffer) -> Void, audioOutput: @escaping (CMSampleBuffer) -> Void) {
        self.outputQueue = queue
        self.videoOutput = videoOutput
        self.audioOutput = audioOutput
        let path = ProcessInfo.processInfo.environment["ROUND_VIDEO_SOURCE"] ?? UserDefaults.standard.string(forKey: "roundVideoSource")
        if let path, (path as NSString).pathExtension == "live" {
            self.liveFeed = LiveCameraFeed(path: path)
            self.fileUrl = nil
            return
        }
        self.liveFeed = nil
        self.fileUrl = path.flatMap { FileManager.default.isReadableFile(atPath: $0) ? URL(fileURLWithPath: $0) : nil }
    }

    deinit {
        self.timer?.cancel()
        self.reader?.cancelReading()
    }

    func start() {
        self.queue.async { [weak self] in
            guard let self, self.timer == nil else {
                return
            }
            let timer = DispatchSource.makeTimerSource(queue: self.queue)
            // A live camera and a file keep their own pace: look for their frames more often, or a file of 25 frames a
            // second would stumble over the 30 of the timer.
            let ticksPerFrame = self.liveFeed != nil ? 2.0 : (self.fileUrl != nil ? 4.0 : 1.0)
            timer.schedule(deadline: .now(), repeating: 1.0 / (Double(Self.frameRate) * ticksPerFrame), leeway: .milliseconds(1))
            timer.setEventHandler { [weak self] in
                self?.tick()
            }
            self.timer = timer
            timer.resume()
        }
    }

    func stop() {
        self.queue.async { [weak self] in
            guard let self else {
                return
            }
            self.timer?.cancel()
            self.timer = nil
            self.reader?.cancelReading()
            self.reader = nil
            self.pendingAudio.removeAll()
            self.pendingVideo = nil
            self.lastVideo = nil
            self.heldElapsed = nil
            self.nextLoopStartTime = nil
            self.syntheticAudioTime = nil
        }
    }

    /// Between the recorded segments a file stands still: each segment goes on from where the last one ended.
    func setHeld(_ isHeld: Bool) {
        self.queue.async { [weak self] in
            guard let self, self.fileUrl != nil, isHeld != (self.heldElapsed != nil) else {
                return
            }
            let now = CMClockGetTime(CMClockGetHostTimeClock())
            if let heldElapsed = self.heldElapsed {
                self.heldElapsed = nil
                self.loopStartTime = CMTimeSubtract(now, heldElapsed)
            } else if self.reader != nil {
                self.heldElapsed = CMTimeSubtract(now, self.loopStartTime)
            }
        }
    }

    private func repeatLastFrame() {
        let time = CACurrentMediaTime()
        if let lastVideo = self.lastVideo, let pixelBuffer = CMSampleBufferGetImageBuffer(lastVideo), time - self.lastHeldFrameTime >= 1.0 / Double(Self.frameRate) {
            self.lastHeldFrameTime = time
            self.emitVideo(pixelBuffer: pixelBuffer)
        }
        self.emitSilence()
    }

    /// As a camera does, drops a frame its consumer has no time for.
    private func emitVideo(_ sampleBuffer: CMSampleBuffer) {
        guard self.framesInFlight.with({ $0 }) < 3 else {
            return
        }
        let _ = self.framesInFlight.modify { $0 + 1 }
        self.outputQueue.async { [weak self] in
            guard let self else {
                return
            }
            let _ = self.framesInFlight.modify { $0 - 1 }
            self.videoOutput(sampleBuffer)
        }
    }

    private func emitAudio(_ sampleBuffer: CMSampleBuffer) {
        self.outputQueue.async { [weak self] in
            self?.audioOutput(sampleBuffer)
        }
    }

    private func tick() {
        if let liveFeed = self.liveFeed {
            self.tickCount += 1
            if let pixelBuffer = liveFeed.nextFrame() {
                let _ = self.syntheticFaceValue.swap(nil)
                self.emitVideo(pixelBuffer: pixelBuffer)
                self.emitSilence()
            } else if liveFeed.isActive {
                self.emitSilence()
            } else if self.tickCount % 2 == 0 {
                self.drawFrame()
            }
        } else if self.heldElapsed != nil {
            self.repeatLastFrame()
        } else if self.fileUrl != nil {
            self.readFile()
        } else {
            self.drawFrame()
        }
    }

    // MARK: - File

    /// One run through the file, opened and with its first frame decoded.
    private final class Playback {
        let reader: AVAssetReader
        let videoOutput: AVAssetReaderOutput
        let audioOutput: AVAssetReaderOutput?
        let firstFrame: CMSampleBuffer

        init(reader: AVAssetReader, videoOutput: AVAssetReaderOutput, audioOutput: AVAssetReaderOutput?, firstFrame: CMSampleBuffer) {
            self.reader = reader
            self.videoOutput = videoOutput
            self.audioOutput = audioOutput
            self.firstFrame = firstFrame
        }
    }

    private func openReader() {
        guard let fileUrl = self.fileUrl else {
            return
        }
        self.reader = nil
        self.pendingAudio.removeAll()
        self.pendingVideo = nil
        guard let playback = self.nextPlayback.swap(nil) ?? Self.openPlayback(fileUrl: fileUrl) else {
            return
        }
        self.reader = playback.reader
        self.videoTrackOutput = playback.videoOutput
        self.audioTrackOutput = playback.audioOutput
        self.pendingVideo = playback.firstFrame
        self.sourceStartTime = playback.firstFrame.presentationTimeStamp
        let now = CMClockGetTime(CMClockGetHostTimeClock())
        if let nextLoopStartTime = self.nextLoopStartTime, abs(CMTimeSubtract(now, nextLoopStartTime).seconds) < 0.5 {
            self.loopStartTime = nextLoopStartTime
        } else {
            self.loopStartTime = now
        }
        self.nextLoopStartTime = nil

        // Opening the file takes a while, which must not be seen when it starts over.
        let nextPlayback = self.nextPlayback
        DispatchQueue.global(qos: .utility).async {
            let _ = nextPlayback.swap(Self.openPlayback(fileUrl: fileUrl))
        }
    }

    private static func openPlayback(fileUrl: URL) -> Playback? {
        let asset = AVURLAsset(url: fileUrl)
        guard let videoTrack = asset.tracks(withMediaType: .video).first, let reader = try? AVAssetReader(asset: asset) else {
            return nil
        }
        let videoSettings: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
            kCVPixelBufferMetalCompatibilityKey as String: true
        ]
        let videoOutput: AVAssetReaderOutput
        if videoTrack.preferredTransform.isIdentity {
            videoOutput = AVAssetReaderTrackOutput(track: videoTrack, outputSettings: videoSettings)
        } else {
            // The composition turns the file's frames upright.
            let compositionOutput = AVAssetReaderVideoCompositionOutput(videoTracks: [videoTrack], videoSettings: videoSettings)
            let composition = AVMutableVideoComposition(propertiesOf: asset)
            composition.frameDuration = CMTime(value: 1, timescale: Self.frameRate)
            compositionOutput.videoComposition = composition
            videoOutput = compositionOutput
        }
        videoOutput.alwaysCopiesSampleData = false
        guard reader.canAdd(videoOutput) else {
            return nil
        }
        reader.add(videoOutput)
        var audioTrackOutput: AVAssetReaderOutput?
        if let audioTrack = asset.tracks(withMediaType: .audio).first {
            let audioOutput = AVAssetReaderTrackOutput(track: audioTrack, outputSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: Self.audioSampleRate,
                AVNumberOfChannelsKey: 1,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false
            ])
            if reader.canAdd(audioOutput) {
                reader.add(audioOutput)
                audioTrackOutput = audioOutput
            }
        }
        guard reader.startReading() else {
            return nil
        }
        guard let firstFrame = videoOutput.copyNextSampleBuffer() else {
            return nil
        }
        return Playback(reader: reader, videoOutput: videoOutput, audioOutput: audioTrackOutput, firstFrame: firstFrame)
    }

    private func readFile() {
        if self.reader == nil {
            self.openReader()
        }
        guard let videoTrackOutput = self.videoTrackOutput, self.reader != nil else {
            return
        }
        if self.pendingVideo == nil {
            self.pendingVideo = videoTrackOutput.copyNextSampleBuffer()
        }
        var elapsed = CMTimeSubtract(CMClockGetTime(CMClockGetHostTimeClock()), self.loopStartTime)
        // A slow computer skips frames, as a camera would, so that the picture keeps its pace.
        var skippedCount = 0
        while skippedCount < 8, let frame = self.pendingVideo, CMTimeSubtract(elapsed, CMTimeSubtract(frame.presentationTimeStamp, self.sourceStartTime ?? .zero)).seconds > 0.05, let nextFrame = videoTrackOutput.copyNextSampleBuffer() {
            self.pendingVideo = nextFrame
            skippedCount += 1
        }
        if let frame = self.pendingVideo {
            let frameTime = CMTimeSubtract(frame.presentationTimeStamp, self.sourceStartTime ?? .zero)
            let lag = CMTimeSubtract(elapsed, frameTime)
            if lag.seconds > 1.0 {
                // Far too slow for the file's pace: play on from here, rather than run after the clock.
                self.loopStartTime = CMTimeAdd(self.loopStartTime, lag)
                elapsed = frameTime
            }
            if CMTimeCompare(frameTime, elapsed) <= 0 {
                self.pendingVideo = nil
                let duration = CMSampleBufferGetDuration(frame)
                self.lastFrameEndTime = CMTimeAdd(frameTime, duration.isNumeric && duration.seconds > 0.0 ? duration : CMTime(value: 1, timescale: 25))
                self.lastVideo = frame
                if let retimed = self.retimed(frame) {
                    self.emitVideo(retimed)
                }
            }
        } else {
            self.nextLoopStartTime = CMTimeAdd(self.loopStartTime, self.lastFrameEndTime)
            self.reader?.cancelReading()
            self.reader = nil
        }

        if self.audioTrackOutput == nil {
            self.emitSilence()
            return
        }
        while self.reader != nil {
            if self.pendingAudio.isEmpty, let buffer = self.audioTrackOutput?.copyNextSampleBuffer() {
                self.pendingAudio = Self.microphoneBuffers(buffer)
            }
            guard let audio = self.pendingAudio.first, CMTimeCompare(CMTimeSubtract(audio.presentationTimeStamp, self.sourceStartTime ?? .zero), elapsed) <= 0 else {
                break
            }
            self.pendingAudio.removeFirst()
            if let retimed = self.retimed(audio) {
                self.emitAudio(retimed)
            }
        }
    }

    /// A file's sound comes in longer pieces than a microphone's, and a recording ends on a whole one.
    private static func microphoneBuffers(_ sampleBuffer: CMSampleBuffer) -> [CMSampleBuffer] {
        let count = CMSampleBufferGetNumSamples(sampleBuffer)
        return stride(from: 0, to: count, by: 1024).compactMap { start in
            var result: CMSampleBuffer?
            let range = CFRange(location: start, length: min(1024, count - start))
            guard CMSampleBufferCopySampleBufferForRange(allocator: kCFAllocatorDefault, sampleBuffer: sampleBuffer, sampleRange: range, sampleBufferOut: &result) == noErr else {
                return nil
            }
            return result
        }
    }

    private func retimed(_ sampleBuffer: CMSampleBuffer) -> CMSampleBuffer? {
        let offset = CMTimeSubtract(self.loopStartTime, self.sourceStartTime ?? .zero)
        var count: CMItemCount = 0
        guard CMSampleBufferGetSampleTimingInfoArray(sampleBuffer, entryCount: 0, arrayToFill: nil, entriesNeededOut: &count) == noErr, count > 0 else {
            return nil
        }
        var timing = [CMSampleTimingInfo](repeating: CMSampleTimingInfo(), count: count)
        guard CMSampleBufferGetSampleTimingInfoArray(sampleBuffer, entryCount: count, arrayToFill: &timing, entriesNeededOut: &count) == noErr else {
            return nil
        }
        for index in 0 ..< timing.count {
            timing[index].presentationTimeStamp = CMTimeAdd(timing[index].presentationTimeStamp, offset)
            timing[index].decodeTimeStamp = .invalid
        }
        var result: CMSampleBuffer?
        guard CMSampleBufferCreateCopyWithNewTiming(allocator: kCFAllocatorDefault, sampleBuffer: sampleBuffer, sampleTimingEntryCount: timing.count, sampleTimingArray: &timing, sampleBufferOut: &result) == noErr else {
            return nil
        }
        return result
    }

    // MARK: - Drawn face

    private func drawFrame() {
        let width = 720
        let height = 960
        let time = Double(self.syntheticFrameIndex) / Double(Self.frameRate)
        self.syntheticFrameIndex += 1

        let center = CGPoint(x: 360.0 + sin(time * 0.9) * 50.0, y: 480.0 + sin(time * 0.6) * 20.0)
        let angle = CGFloat(sin(time * 0.7) * 0.18)
        let eyeOffset: CGFloat = 62.0
        func eye(_ side: CGFloat) -> CGPoint {
            return CGPoint(x: center.x + cos(angle) * eyeOffset * side, y: center.y + sin(angle) * eyeOffset * side)
        }

        guard let image = Self.drawnImage(width: width, height: height, center: center, angle: angle, eyeOffset: eyeOffset, time: time),
              let pixelBuffer = Self.pixelBuffer(width: width, height: height) else {
            return
        }
        Self.ciContext.render(CIImage(cgImage: image), to: pixelBuffer)

        // As recorded: the middle square, mirrored.
        func recorded(_ point: CGPoint) -> CGPoint {
            return CGPoint(x: 0.5 - (point.x - CGFloat(width) / 2.0) / CGFloat(width), y: 0.5 + (point.y - CGFloat(height) / 2.0) / CGFloat(width))
        }
        let face = RoundVideoFace(leftEye: recorded(eye(1.0)), rightEye: recorded(eye(-1.0)), eyeDistance: eyeOffset * 2.0 / CGFloat(width))
        let _ = self.syntheticFaceValue.swap(face)
        self.emitVideo(pixelBuffer: pixelBuffer)
        self.emitSilence()
    }

    private func emitVideo(pixelBuffer: CVPixelBuffer) {
        var format: CMVideoFormatDescription?
        guard CMVideoFormatDescriptionCreateForImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescriptionOut: &format) == noErr, let format else {
            return
        }
        var timing = CMSampleTimingInfo(duration: CMTime(value: 1, timescale: Self.frameRate), presentationTimeStamp: CMClockGetTime(CMClockGetHostTimeClock()), decodeTimeStamp: .invalid)
        var sampleBuffer: CMSampleBuffer?
        guard CMSampleBufferCreateReadyWithImageBuffer(allocator: kCFAllocatorDefault, imageBuffer: pixelBuffer, formatDescription: format, sampleTiming: &timing, sampleBufferOut: &sampleBuffer) == noErr, let sampleBuffer else {
            return
        }
        self.emitVideo(sampleBuffer)
    }

    private static let ciContext = CIContext()

    private static func pixelBuffer(width: Int, height: Int) -> CVPixelBuffer? {
        let attributes: [String: Any] = [
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as NSDictionary
        ]
        var pixelBuffer: CVPixelBuffer?
        CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, attributes as CFDictionary, &pixelBuffer)
        return pixelBuffer
    }

    private static func drawnImage(width: Int, height: Int, center: CGPoint, angle: CGFloat, eyeOffset: CGFloat, time: Double) -> CGImage? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format).image { rendererContext in
            let context = rendererContext.cgContext
            context.setFillColor(UIColor(red: 0.36, green: 0.55, blue: 0.72, alpha: 1.0).cgColor)
            context.fill(CGRect(x: 0.0, y: 0.0, width: CGFloat(width), height: CGFloat(height)))
            context.translateBy(x: center.x, y: center.y)
            context.rotate(by: angle)
            // The proportions of the masks' canvas.
            let unit = eyeOffset / 100.0
            context.scaleBy(x: unit, y: unit)
            context.setFillColor(UIColor(red: 0.20, green: 0.30, blue: 0.45, alpha: 1.0).cgColor)
            context.fillEllipse(in: CGRect(x: -330.0, y: 380.0, width: 660.0, height: 700.0))
            context.setFillColor(UIColor(red: 0.96, green: 0.78, blue: 0.65, alpha: 1.0).cgColor)
            context.fillEllipse(in: CGRect(x: -230.0, y: -370.0, width: 460.0, height: 720.0))
            for side in [-1.0, 1.0] as [CGFloat] {
                context.setFillColor(UIColor.white.cgColor)
                context.fillEllipse(in: CGRect(x: side * 100.0 - 42.0, y: -26.0, width: 84.0, height: 52.0))
                context.setFillColor(UIColor(white: 0.12, alpha: 1.0).cgColor)
                context.fillEllipse(in: CGRect(x: side * 100.0 - 18.0, y: -18.0, width: 36.0, height: 36.0))
            }
            let mouth = 18.0 + abs(sin(time * 5.0)) * 44.0
            context.setFillColor(UIColor(red: 0.62, green: 0.16, blue: 0.18, alpha: 1.0).cgColor)
            context.fillEllipse(in: CGRect(x: -62.0, y: 210.0 - mouth / 2.0, width: 124.0, height: mouth))
        }.cgImage
    }

    // MARK: - Silence

    private func emitSilence() {
        let now = CMClockGetTime(CMClockGetHostTimeClock())
        let timescale = CMTimeScale(Self.audioSampleRate)
        var time = self.syntheticAudioTime ?? CMTimeConvertScale(now, timescale: timescale, method: .default)
        while CMTimeCompare(time, now) < 0 {
            let sampleCount = 1024
            if let sampleBuffer = Self.silence(sampleCount: sampleCount, time: time) {
                self.emitAudio(sampleBuffer)
            }
            time = CMTimeAdd(time, CMTime(value: CMTimeValue(sampleCount), timescale: timescale))
        }
        self.syntheticAudioTime = time
    }

    private static func silence(sampleCount: Int, time: CMTime) -> CMSampleBuffer? {
        var description = AudioStreamBasicDescription(mSampleRate: Self.audioSampleRate, mFormatID: kAudioFormatLinearPCM, mFormatFlags: kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked, mBytesPerPacket: 2, mFramesPerPacket: 1, mBytesPerFrame: 2, mChannelsPerFrame: 1, mBitsPerChannel: 16, mReserved: 0)
        var format: CMAudioFormatDescription?
        guard CMAudioFormatDescriptionCreate(allocator: kCFAllocatorDefault, asbd: &description, layoutSize: 0, layout: nil, magicCookieSize: 0, magicCookie: nil, extensions: nil, formatDescriptionOut: &format) == noErr, let format else {
            return nil
        }
        let length = sampleCount * 2
        var block: CMBlockBuffer?
        guard CMBlockBufferCreateWithMemoryBlock(allocator: kCFAllocatorDefault, memoryBlock: nil, blockLength: length, blockAllocator: kCFAllocatorDefault, customBlockSource: nil, offsetToData: 0, dataLength: length, flags: kCMBlockBufferAssureMemoryNowFlag, blockBufferOut: &block) == noErr, let block,
              CMBlockBufferFillDataBytes(with: 0, blockBuffer: block, offsetIntoDestination: 0, dataLength: length) == noErr else {
            return nil
        }
        var sampleBuffer: CMSampleBuffer?
        guard CMAudioSampleBufferCreateReadyWithPacketDescriptions(allocator: kCFAllocatorDefault, dataBuffer: block, formatDescription: format, sampleCount: sampleCount, presentationTimeStamp: time, packetDescriptions: nil, sampleBufferOut: &sampleBuffer) == noErr else {
            return nil
        }
        return sampleBuffer
    }
}

/// Reads the frames a helper app on the computer writes into a shared file: a header of 64 bytes (magic, width, height
/// and slot count as `UInt32`, the number of the last frame as `UInt64`), then the slots, each a biplanar 4:2:0 picture.
private final class LiveCameraFeed {
    private static let magic: UInt32 = 0x4C495645
    private static let headerSize = 64
    private static let timeout = 1.0

    private let path: String
    private var base: UnsafeMutableRawPointer?
    private var mappedSize = 0
    private var width = 0
    private var height = 0
    private var slotCount = 0
    private var pool: CVPixelBufferPool?
    private var lastNumber: UInt64 = 0
    private var lastFrameAt = 0.0
    private var lastOpenedAt = 0.0

    init(path: String) {
        self.path = path
    }

    deinit {
        self.unmap()
    }

    /// Whether frames have come lately.
    var isActive: Bool {
        return CACurrentMediaTime() - self.lastFrameAt < Self.timeout
    }

    /// The newest frame, once.
    func nextFrame() -> CVPixelBuffer? {
        if !self.isActive, CACurrentMediaTime() - self.lastOpenedAt > Self.timeout {
            // The helper makes a new file each time it starts.
            self.open()
        }
        guard let base = self.base, let pool = self.pool else {
            return nil
        }
        let number = (base + 16).load(as: UInt64.self)
        guard number != 0, number != self.lastNumber else {
            return nil
        }
        var pixelBuffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(kCFAllocatorDefault, pool, &pixelBuffer) == kCVReturnSuccess, let pixelBuffer else {
            return nil
        }
        CVPixelBufferLockBaseAddress(pixelBuffer, [])
        defer {
            CVPixelBufferUnlockBaseAddress(pixelBuffer, [])
        }
        var source = base + Self.headerSize + Int(number % UInt64(self.slotCount)) * (self.width * self.height * 3 / 2)
        for plane in 0 ..< 2 {
            guard let target = CVPixelBufferGetBaseAddressOfPlane(pixelBuffer, plane) else {
                return nil
            }
            let stride = CVPixelBufferGetBytesPerRowOfPlane(pixelBuffer, plane)
            for row in 0 ..< (plane == 0 ? self.height : self.height / 2) {
                memcpy(target + row * stride, source, self.width)
                source += self.width
            }
        }
        self.lastNumber = number
        self.lastFrameAt = CACurrentMediaTime()
        return pixelBuffer
    }

    private func open() {
        self.lastOpenedAt = CACurrentMediaTime()
        self.unmap()
        let file = Darwin.open(self.path, O_RDONLY)
        guard file >= 0 else {
            return
        }
        defer {
            close(file)
        }
        var info = stat()
        guard fstat(file, &info) == 0, info.st_size > Self.headerSize else {
            return
        }
        let size = Int(info.st_size)
        guard let base = mmap(nil, size, PROT_READ, MAP_SHARED, file, 0), base != MAP_FAILED else {
            return
        }
        let header = (0 ..< 4).map { base.load(fromByteOffset: $0 * 4, as: UInt32.self) }
        let width = Int(header[1])
        let height = Int(header[2])
        let slotCount = Int(header[3])
        guard header[0] == Self.magic, width > 0, width <= 4096, width % 2 == 0, height > 0, height <= 4096, height % 2 == 0, slotCount > 0, slotCount <= 16, size >= Self.headerSize + width * height * 3 / 2 * slotCount else {
            munmap(base, size)
            return
        }
        let attributes: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_420YpCbCr8BiPlanarFullRange,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferMetalCompatibilityKey as String: true,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as NSDictionary
        ]
        var pool: CVPixelBufferPool?
        CVPixelBufferPoolCreate(kCFAllocatorDefault, nil, attributes as CFDictionary, &pool)
        self.base = base
        self.mappedSize = size
        self.width = width
        self.height = height
        self.slotCount = slotCount
        self.pool = pool
        self.lastNumber = 0
    }

    private func unmap() {
        if let base = self.base {
            munmap(base, self.mappedSize)
        }
        self.base = nil
        self.pool = nil
    }
}
#endif
