import AVFoundation
import Flutter
import UIKit
import VideoToolbox

final class VideoEnginePlugin: NSObject, FlutterStreamHandler {
    private static let methodChannelName = "com.cutcraft.video_editor/engine"
    private static let progressChannelName = "com.cutcraft.video_editor/export_progress"

    private var progressSink: FlutterEventSink?
    private var activeExportSession: AVAssetExportSession?
    private var progressTimer: Timer?

    static func register(with messenger: FlutterBinaryMessenger) {
        let instance = VideoEnginePlugin()
        let methodChannel = FlutterMethodChannel(
            name: methodChannelName,
            binaryMessenger: messenger
        )
        methodChannel.setMethodCallHandler(instance.handle)

        let eventChannel = FlutterEventChannel(
            name: progressChannelName,
            binaryMessenger: messenger
        )
        eventChannel.setStreamHandler(instance)
    }

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        progressSink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        progressSink = nil
        return nil
    }

    private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "setKeepAwake":
            let args = call.arguments as? [String: Any]
            let enabled = (args?["enabled"] as? Bool) ?? false
            DispatchQueue.main.async {
                UIApplication.shared.isIdleTimerDisabled = enabled
            }
            result(nil)

        case "getDeviceCapabilities":
            let supportsHevc = VTIsHardwareDecodeSupported(kCMVideoCodecType_HEVC)
            result([
                "maxSupportedHeight": 2160,
                "supportsHevcEncoding": supportsHevc,
                "supports60Fps4k": true,
                "deviceModel": UIDevice.current.model,
            ])

        case "getMediaMetadata":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String else {
                result(FlutterError(code: "INVALID_ARGS", message: "Missing path", details: nil))
                return
            }
            let asset = AVURLAsset(url: URL(fileURLWithPath: path))
            let durationMs = Int(CMTimeGetSeconds(asset.duration) * 1000)
            let videoTrack = asset.tracks(withMediaType: .video).first
            let size = videoTrack?.naturalSize ?? CGSize(width: 1080, height: 1920)
            result([
                "width": Int(abs(size.width)),
                "height": Int(abs(size.height)),
                "durationMs": max(durationMs, 0),
                "rotation": 0,
                "bitrateBps": Int(videoTrack?.estimatedDataRate ?? 0),
            ])

        case "generateThumbnails":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String else {
                result([])
                return
            }
            let count = (args["count"] as? Int) ?? 8
            DispatchQueue.global(qos: .userInitiated).async {
                let data = self.extractThumbnails(path: path, count: count)
                DispatchQueue.main.async {
                    result(data)
                }
            }

        case "extractAudioWaveform":
            guard let args = call.arguments as? [String: Any],
                  let path = args["path"] as? String else {
                result([])
                return
            }
            let sampleCount = (args["sampleCount"] as? Int) ?? 72
            DispatchQueue.global(qos: .userInitiated).async {
                let peaks = self.extractAudioWaveform(path: path, sampleCount: sampleCount)
                DispatchQueue.main.async {
                    result(peaks)
                }
            }

        case "exportVideo":
            handleExport(call, result: result)

        case "cancelExport":
            cancelActiveExport()
            result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    private func extractThumbnails(path: String, count: Int) -> [FlutterStandardTypedData] {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        generator.maximumSize = CGSize(width: 160, height: 90)

        let totalSec = CMTimeGetSeconds(asset.duration)
        guard totalSec > 0, count > 0 else { return [] }

        var frames: [FlutterStandardTypedData] = []
        for i in 0..<count {
            let t = CMTime(seconds: (Double(i) / Double(count)) * totalSec, preferredTimescale: 600)
            if let cgImage = try? generator.copyCGImage(at: t, actualTime: nil),
               let jpeg = UIImage(cgImage: cgImage).jpegData(compressionQuality: 0.7) {
                frames.append(FlutterStandardTypedData(bytes: jpeg))
            }
        }
        return frames
    }

    private func extractAudioWaveform(path: String, sampleCount: Int) -> [Double] {
        guard sampleCount > 0 else { return [] }
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        guard let track = asset.tracks(withMediaType: .audio).first,
              let reader = try? AVAssetReader(asset: asset) else {
            return []
        }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 16,
            AVLinearPCMIsBigEndianKey: false,
            AVLinearPCMIsFloatKey: false,
            AVLinearPCMIsNonInterleaved: false,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        reader.add(output)
        guard reader.startReading() else { return [] }

        var peaks: [Double] = []
        while let sampleBuffer = output.copyNextSampleBuffer(), peaks.count < 1600 {
            guard let blockBuffer = CMSampleBufferGetDataBuffer(sampleBuffer) else { continue }
            let length = CMBlockBufferGetDataLength(blockBuffer)
            var data = Data(count: length)
            data.withUnsafeMutableBytes { raw in
                if let base = raw.baseAddress {
                    CMBlockBufferCopyDataBytes(blockBuffer, atOffset: 0, dataLength: length, destination: base)
                }
            }
            let peak = data.withUnsafeBytes { raw -> Int in
                let samples = raw.bindMemory(to: Int16.self)
                var maxVal = 0
                for s in samples {
                    let v = abs(Int(s))
                    if v > maxVal { maxVal = v }
                }
                return maxVal
            }
            peaks.append(min(max(Double(peak) / 32768.0, 0.04), 1.0))
        }
        guard !peaks.isEmpty else { return [] }
        let step = max(Double(peaks.count) / Double(sampleCount), 1.0)
        return (0..<sampleCount).map { i in
            let start = min(Int(Double(i) * step), peaks.count - 1)
            let end = min(max(Int(Double(i + 1) * step), start + 1), peaks.count)
            return peaks[start..<end].max() ?? 0.04
        }
    }

    private func handleExport(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        guard let args = call.arguments as? [String: Any],
              let project = args["project"] as? [String: Any],
              let exportConfig = args["exportConfig"] as? [String: Any],
              let outputPath = args["outputPath"] as? String,
              let clips = project["clips"] as? [[String: Any]],
              !clips.isEmpty else {
            result(FlutterError(code: "INVALID_ARGS", message: "Missing export arguments", details: nil))
            return
        }

        let targetHeight = (exportConfig["height"] as? Int) ?? 1080
        let presetName = avPreset(forHeight: targetHeight)
        let composition = AVMutableComposition()
        guard let videoCompTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            result(FlutterError(code: "TRACK_ERROR", message: "Failed to create video track", details: nil))
            return
        }
        let audioCompTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)

        var cursor = CMTime.zero
        for clip in clips {
            guard let srcPath = clip["sourcePath"] as? String else { continue }
            let trimStartMs = (clip["trimStartMs"] as? NSNumber)?.doubleValue ?? 0
            let trimEndMs = (clip["trimEndMs"] as? NSNumber)?.doubleValue ?? 0
            let isMuted = (clip["isMuted"] as? Bool) ?? false

            let asset = AVURLAsset(url: URL(fileURLWithPath: srcPath))
            let start = CMTime(seconds: trimStartMs / 1000.0, preferredTimescale: 600)
            let duration = CMTime(seconds: max((trimEndMs - trimStartMs) / 1000.0, 0.1), preferredTimescale: 600)
            let range = CMTimeRange(start: start, duration: duration)

            if let srcVideo = asset.tracks(withMediaType: .video).first {
                try? videoCompTrack.insertTimeRange(range, of: srcVideo, at: cursor)
            }
            if !isMuted, let srcAudio = asset.tracks(withMediaType: .audio).first {
                try? audioCompTrack?.insertTimeRange(range, of: srcAudio, at: cursor)
            }
            cursor = CMTimeAdd(cursor, duration)
        }

        guard let exportSession = AVAssetExportSession(asset: composition, presetName: presetName) else {
            result(FlutterError(code: "EXPORT_INIT", message: "Cannot create AVAssetExportSession", details: nil))
            return
        }

        let outputURL = URL(fileURLWithPath: outputPath)
        try? FileManager.default.removeItem(at: outputURL)
        exportSession.outputURL = outputURL
        exportSession.outputFileType = .mp4
        exportSession.shouldOptimizeForNetworkUse = true

        cancelActiveExport()
        activeExportSession = exportSession

        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] _ in
            guard let self = self, let session = self.activeExportSession else { return }
            self.emitProgress(progress: Double(session.progress), status: "running", outputPath: nil, error: nil)
        }

        exportSession.exportAsynchronously { [weak self] in
            DispatchQueue.main.async {
                self?.progressTimer?.invalidate()
                self?.progressTimer = nil
                switch exportSession.status {
                case .completed:
                    self?.emitProgress(progress: 1.0, status: "completed", outputPath: outputPath, error: nil)
                case .cancelled:
                    self?.emitProgress(progress: 0.0, status: "cancelled", outputPath: nil, error: nil)
                default:
                    self?.emitProgress(progress: 0.0, status: "error", outputPath: nil, error: exportSession.error?.localizedDescription ?? "Export failed")
                }
            }
        }
        result(outputPath)
    }

    private func avPreset(forHeight height: Int) -> String {
        switch height {
        case ...360: return AVAssetExportPresetLowQuality
        case ...540: return AVAssetExportPresetMediumQuality
        case ...720: return AVAssetExportPreset1280x720
        case ...1080: return AVAssetExportPreset1920x1080
        default: return AVAssetExportPreset3840x2160
        }
    }

    private func cancelActiveExport() {
        progressTimer?.invalidate()
        progressTimer = nil
        activeExportSession?.cancelExport()
        activeExportSession = nil
    }

    private func emitProgress(progress: Double, status: String, outputPath: String?, error: String?) {
        progressSink?([
            "progress": progress,
            "status": status,
            "outputPath": outputPath as Any,
            "errorMessage": error as Any,
        ])
    }
}
