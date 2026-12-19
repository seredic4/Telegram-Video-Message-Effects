import Foundation
import AVFoundation

/// The part of a segment that is joined to its neighbours. At a join it has both picture and sound: a recording's sound
/// ends a little before its picture, and its first frame may stand still while the encoder starts.
private func videoMessageJoinedTimeRange(asset: AVAsset, isFirst: Bool, isLast: Bool) -> CMTimeRange {
    let maxTrim = CMTime(value: 1, timescale: 2)
    var start = CMTime.zero
    var end = asset.duration
    guard let videoTrack = asset.tracks(withMediaType: .video).first, end.seconds > 1.5 else {
        return CMTimeRange(start: start, end: end)
    }

    if !isLast, let audioTrack = asset.tracks(withMediaType: .audio).first {
        let commonEnd = CMTimeMinimum(videoTrack.timeRange.end, audioTrack.timeRange.end)
        if CMTimeCompare(commonEnd, end) < 0 && CMTimeCompare(CMTimeSubtract(end, commonEnd), maxTrim) <= 0 {
            end = commonEnd
        }
    }
    if isLast, !isFirst, CMTimeCompare(videoTrack.timeRange.end, end) < 0, CMTimeCompare(CMTimeSubtract(end, videoTrack.timeRange.end), maxTrim) <= 0 {
        // Sound alone at the end would show a black frame.
        end = videoTrack.timeRange.end
    }
    if !isFirst, #available(iOS 16.0, *), let cursor = videoTrack.makeSampleCursorAtFirstSampleInDecodeOrder() {
        // The cursor counts in the media's time, which the track may start later than.
        var mediaOffset = CMTime.zero
        if let mapping = videoTrack.segments.first(where: { !$0.isEmpty })?.timeMapping {
            mediaOffset = CMTimeSubtract(mapping.source.start, mapping.target.start)
        }
        var previousTime = CMTimeSubtract(cursor.presentationTimeStamp, mediaOffset)
        while cursor.stepInPresentationOrder(byCount: 1) == 1 {
            let time = CMTimeSubtract(cursor.presentationTimeStamp, mediaOffset)
            if CMTimeCompare(time, maxTrim) > 0 {
                break
            }
            if CMTimeSubtract(time, previousTime).seconds > 0.1 {
                start = time
            }
            previousTime = time
        }
    }
    return CMTimeRange(start: start, end: end)
}

/// A round video recorded with pauses, as one. The preview and the sent file are both made from it.
public func joinedVideoMessageComposition(paths: [String]) -> AVComposition {
    let composition = AVMutableComposition()
    var currentTime = CMTime.zero

    for (index, path) in paths.enumerated() {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        let timeRange = videoMessageJoinedTimeRange(asset: asset, isFirst: index == 0, isLast: index == paths.count - 1)
        do {
            try composition.insertTimeRange(timeRange, of: asset, at: currentTime)
            currentTime = CMTimeAdd(currentTime, timeRange.duration)
        } catch {
        }
    }
    return composition
}
