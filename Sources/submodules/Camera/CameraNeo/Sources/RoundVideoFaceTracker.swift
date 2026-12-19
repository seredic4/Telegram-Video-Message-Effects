import Foundation
import AVFoundation
import CoreImage
import CoreVideo
import ImageIO
import QuartzCore
import Vision
import SwiftSignalKit
import Camera

/// Finds the eyes in the camera's frames, off the queue the frames come on: a frame that arrives while the last one is
/// being looked at is skipped.
final class RoundVideoFaceTracker {
    private struct State {
        var face: RoundVideoFace?
        var lastSeenAt: Double = 0.0
        /// When the last frame was looked at, with or without a face. While no frames come, the face is not lost.
        var lastLookedAt: Double = 0.0
    }

    /// A face lost for longer than this takes its mask off.
    #if targetEnvironment(simulator)
    // The simulator's detectors miss a head in full profile.
    private static let lostFaceTimeout = 1.2
    #else
    private static let lostFaceTimeout = 0.4
    #endif

    private let queue = DispatchQueue(label: "Camera.FaceTracker", qos: .userInitiated)
    private let state = Atomic<State>(value: State())
    private let isBusy = Atomic<Bool>(value: false)
    #if targetEnvironment(simulator)
    private let lastProcessedAt = Atomic<Double>(value: 0.0)
    #endif

    var face: RoundVideoFace? {
        return self.state.with { state in
            guard let face = state.face, state.lastLookedAt - state.lastSeenAt < Self.lostFaceTimeout else {
                return nil
            }
            return face
        }
    }

    func reset() {
        let _ = self.state.swap(State())
    }

    func process(pixelBuffer: CVPixelBuffer, quarterTurns: Int, mirrored: Bool) {
        #if targetEnvironment(simulator)
        // Its detector runs on the processor: fifteen looks a second are enough to follow a head.
        let timestamp = CACurrentMediaTime()
        guard timestamp - self.lastProcessedAt.with({ $0 }) >= 0.06 else {
            return
        }
        #endif
        guard !self.isBusy.swap(true) else {
            return
        }
        #if targetEnvironment(simulator)
        let _ = self.lastProcessedAt.swap(timestamp)
        #endif
        self.queue.async { [weak self] in
            guard let self else {
                return
            }
            let detected = Self.detect(pixelBuffer: pixelBuffer, quarterTurns: quarterTurns, mirrored: mirrored)
            let _ = self.isBusy.swap(false)
            let now = CACurrentMediaTime()
            guard let detected else {
                let _ = self.state.modify { state in
                    var state = state
                    state.lastLookedAt = now
                    return state
                }
                return
            }
            let _ = self.state.modify { state in
                var face = detected
                if let previous = state.face, now - state.lastSeenAt < Self.lostFaceTimeout {
                    // Still faces are smoothed, moving ones followed at once.
                    let dx = (detected.leftEye.x + detected.rightEye.x - previous.leftEye.x - previous.rightEye.x) / 2.0
                    let dy = (detected.leftEye.y + detected.rightEye.y - previous.leftEye.y - previous.rightEye.y) / 2.0
                    let movement = sqrt(dx * dx + dy * dy) / max(0.01, previous.eyeDistance)
                    face = previous.interpolated(to: detected, amount: min(1.0, 0.35 + movement * 4.0))
                }
                return State(face: face, lastSeenAt: now, lastLookedAt: now)
            }
        }
    }

    /// The same turns and mirroring as `sourceCoordinate` in CameraNeo.metal.
    private static func imageOrientation(quarterTurns: Int, mirrored: Bool) -> CGImagePropertyOrientation {
        switch quarterTurns {
        case 1:
            return mirrored ? .leftMirrored : .right
        case 2:
            return mirrored ? .downMirrored : .down
        case 3:
            return mirrored ? .rightMirrored : .left
        default:
            return mirrored ? .upMirrored : .up
        }
    }

    #if targetEnvironment(simulator)
    /// In the simulator Vision finds the face, but returns meaningless points for its eyes. Only used on `queue`.
    private static let simulatorDetector = CIDetector(ofType: CIDetectorTypeFace, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])

    private static func detect(pixelBuffer: CVPixelBuffer, quarterTurns: Int, mirrored: Bool) -> RoundVideoFace? {
        // At this size it is five times faster, and as precise within a few pixels.
        let sourceImage = CIImage(cvPixelBuffer: pixelBuffer).oriented(Self.imageOrientation(quarterTurns: quarterTurns, mirrored: mirrored))
        let scale = min(1.0, 400.0 / min(sourceImage.extent.width, sourceImage.extent.height))
        let image = sourceImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let faces = Self.simulatorDetector?.features(in: image, options: [CIDetectorSmile: true]).compactMap { $0 as? CIFaceFeature } ?? []
        let feature = faces.max(by: { $0.bounds.width < $1.bounds.width })
        let extent = image.extent
        let shortestSide = min(extent.width, extent.height)

        func position(_ point: CGPoint) -> CGPoint {
            return CGPoint(x: 0.5 + (point.x - extent.midX) / shortestSide, y: 0.5 - (point.y - extent.midY) / shortestSide)
        }

        // The detector loses the eyes of a head turned aside, or puts them elsewhere; Vision still finds the head then, and
        // the eyes are at the same place in its box.
        let request = VNDetectFaceRectanglesRequest()
        try? VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: Self.imageOrientation(quarterTurns: quarterTurns, mirrored: mirrored), options: [:]).perform([request])
        let head = request.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width })
        let isTurnedAside = abs(head?.yaw?.doubleValue ?? 0.0) > 0.7
        guard let feature, feature.hasLeftEyePosition, feature.hasRightEyePosition, !isTurnedAside else {
            guard let box = head?.boundingBox else {
                return nil
            }
            func eye(_ x: CGFloat) -> CGPoint {
                return position(CGPoint(x: extent.minX + (box.minX + box.width * x) * extent.width, y: extent.minY + (box.minY + box.height * 0.71) * extent.height))
            }
            return Self.face(eye(0.31), eye(0.72), yaw: 0.0, smile: 0.0, openMouth: 0.0)
        }
        return Self.face(position(feature.leftEyePosition), position(feature.rightEyePosition), yaw: 0.0, smile: feature.hasSmile ? 1.0 : 0.0, openMouth: feature.hasSmile ? 0.8 : 0.0)
    }
    #else
    private static func detect(pixelBuffer: CVPixelBuffer, quarterTurns: Int, mirrored: Bool) -> RoundVideoFace? {
        let request = VNDetectFaceLandmarksRequest()
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: Self.imageOrientation(quarterTurns: quarterTurns, mirrored: mirrored), options: [:])
        do {
            try handler.perform([request])
        } catch {
            return nil
        }
        guard let observation = request.results?.max(by: { $0.boundingBox.width < $1.boundingBox.width }), let landmarks = observation.landmarks else {
            return nil
        }

        let bufferWidth = CGFloat(CVPixelBufferGetWidth(pixelBuffer))
        let bufferHeight = CGFloat(CVPixelBufferGetHeight(pixelBuffer))
        let uprightSize = quarterTurns % 2 == 1 ? CGSize(width: bufferHeight, height: bufferWidth) : CGSize(width: bufferWidth, height: bufferHeight)
        let shortestSide = min(uprightSize.width, uprightSize.height)

        func center(_ region: VNFaceLandmarkRegion2D?) -> CGPoint? {
            guard let region, region.pointCount > 0 else {
                return nil
            }
            let points = region.pointsInImage(imageSize: uprightSize)
            let sum = points.reduce(CGPoint.zero) { CGPoint(x: $0.x + $1.x, y: $0.y + $1.y) }
            let mean = CGPoint(x: sum.x / CGFloat(points.count), y: sum.y / CGFloat(points.count))
            // The recorded square is the middle of the frame. Vision's y runs up.
            return CGPoint(
                x: 0.5 + (mean.x - uprightSize.width / 2.0) / shortestSide,
                y: 0.5 - (mean.y - uprightSize.height / 2.0) / shortestSide
            )
        }
        guard let first = center(landmarks.leftPupil) ?? center(landmarks.leftEye), let second = center(landmarks.rightPupil) ?? center(landmarks.rightEye) else {
            return nil
        }

        // Lips against the distance between the eyes: a smile widens them, a word or a yawn parts them.
        func extent(_ region: VNFaceLandmarkRegion2D?) -> CGSize? {
            guard let region, region.pointCount > 0 else {
                return nil
            }
            let points = region.pointsInImage(imageSize: uprightSize)
            let xs = points.map(\.x)
            let ys = points.map(\.y)
            guard let minX = xs.min(), let maxX = xs.max(), let minY = ys.min(), let maxY = ys.max() else {
                return nil
            }
            return CGSize(width: (maxX - minX) / shortestSide, height: (maxY - minY) / shortestSide)
        }
        let eyeDistance = max(0.01, sqrt(pow(first.x - second.x, 2.0) + pow(first.y - second.y, 2.0)))
        let smile = extent(landmarks.outerLips).map { ($0.width / eyeDistance - 0.85) / 0.25 } ?? 0.0
        let openMouth = extent(landmarks.innerLips).map { ($0.height / eyeDistance - 0.06) / 0.30 } ?? 0.0
        return Self.face(first, second, yaw: CGFloat(observation.yaw?.doubleValue ?? 0.0), smile: max(0.0, min(1.0, smile)), openMouth: max(0.0, min(1.0, openMouth)))
    }
    #endif

    private static func face(_ first: CGPoint, _ second: CGPoint, yaw: CGFloat, smile: CGFloat, openMouth: CGFloat) -> RoundVideoFace? {
        let leftEye = first.x <= second.x ? first : second
        let rightEye = first.x <= second.x ? second : first
        let dx = rightEye.x - leftEye.x
        let dy = rightEye.y - leftEye.y
        let distance = sqrt(dx * dx + dy * dy)
        // The eyes of a face in the frame are neither far outside it nor further apart than it is wide.
        let bounds = CGRect(x: -0.5, y: -0.5, width: 2.0, height: 2.0)
        guard distance > 0.01, distance < 1.0, bounds.contains(leftEye), bounds.contains(rightEye) else {
            return nil
        }
        // A turned head brings the eyes closer together, which must not shrink the mask.
        return RoundVideoFace(leftEye: leftEye, rightEye: rightEye, eyeDistance: distance / max(0.6, cos(yaw)), smile: smile, openMouth: openMouth)
    }
}
