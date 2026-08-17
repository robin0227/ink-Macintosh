import AVFoundation
import AppKit
import Foundation
import SwiftUI
import Vision

struct DevicePairingInfo: Equatable {
    let id: String
    let model: String?
    let rawPayload: String
}

enum DevicePairingQRParser {
    private static let idKeys: Set<String> = [
        "id", "deviceid", "device_id", "device-id", "device"
    ]
    private static let modelKeys: Set<String> = [
        "type", "model", "devicetype", "device_type", "device-model", "devicemodel"
    ]

    static func parse(_ payload: String) -> DevicePairingInfo? {
        let raw = payload.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return nil }

        let decoded = raw.removingPercentEncoding ?? raw
        let query = queryValues(in: decoded)
        let json = jsonValues(in: decoded)
        let explicitID = firstValue(in: [query, json], keys: idKeys)
        let id = normalizeID(explicitID) ?? findID(in: decoded)
        guard let id else { return nil }

        let modelValue = firstValue(in: [query, json], keys: modelKeys)
        let model = normalizeModel(modelValue) ?? normalizeModel(decoded)
        return DevicePairingInfo(id: id, model: model, rawPayload: raw)
    }

    private static func queryValues(in value: String) -> [String: String] {
        var candidates = [value]
        if !value.contains("?") && !value.contains("://") {
            candidates.append("ink://pairing?\(value.trimmingCharacters(in: CharacterSet(charactersIn: "?&")))")
        }

        for candidate in candidates {
            guard let components = URLComponents(string: candidate),
                  let items = components.queryItems,
                  !items.isEmpty else { continue }
            return items.reduce(into: [String: String]()) { result, item in
                guard let value = item.value else { return }
                result[item.name.lowercased()] = value
            }
        }
        return [:]
    }

    private static func jsonValues(in value: String) -> [String: String] {
        guard let data = value.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data),
              let dictionary = object as? [String: Any] else {
            return [:]
        }
        return flatten(dictionary)
    }

    private static func flatten(_ dictionary: [String: Any]) -> [String: String] {
        var result: [String: String] = [:]
        for (key, value) in dictionary {
            let normalizedKey = key.lowercased()
            if let string = value as? String {
                result[normalizedKey] = string
            } else if let number = value as? NSNumber {
                result[normalizedKey] = number.stringValue
            } else if let nested = value as? [String: Any] {
                result.merge(flatten(nested), uniquingKeysWith: { current, _ in current })
            }
        }
        return result
    }

    private static func firstValue(in sources: [[String: String]], keys: Set<String>) -> String? {
        for source in sources {
            for (key, value) in source where keys.contains(key.lowercased()) {
                if !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return value
                }
            }
        }
        return nil
    }

    private static func normalizeID(_ value: String?) -> String? {
        guard let value else { return nil }
        let candidate = value.filter { $0.isASCII && ($0.isLetter || $0.isNumber) }
        return candidate.count == 16 ? candidate : nil
    }

    private static func findID(in value: String) -> String? {
        let nsValue = value as NSString
        let range = NSRange(location: 0, length: nsValue.length)
        let expression = try? NSRegularExpression(pattern: "[A-Za-z0-9]{16}")
        let match = expression?.firstMatch(in: value, options: [], range: range)
        guard let match else { return nil }
        return nsValue.substring(with: match.range)
    }

    private static func normalizeModel(_ value: String?) -> String? {
        guard let value else { return nil }
        let normalized = value.lowercased().replacingOccurrences(of: " ", with: "")
        if normalized.contains("x4") { return "xteink-x4" }
        if normalized.contains("x3") { return "xteink-x3" }
        return nil
    }
}

enum QRCodeImageDecoder {
    enum DecodeError: LocalizedError {
        case cannotLoadImage
        case noQRCode

        var errorDescription: String? {
            switch self {
            case .cannotLoadImage: return "无法读取图片"
            case .noQRCode: return "图片中没有识别到二维码"
            }
        }
    }

    static func decode(from url: URL) throws -> String {
        guard let image = NSImage(contentsOf: url) else {
            throw DecodeError.cannotLoadImage
        }
        var proposedRect = NSRect(origin: .zero, size: image.size)
        guard let cgImage = image.cgImage(forProposedRect: &proposedRect, context: nil, hints: nil) else {
            throw DecodeError.cannotLoadImage
        }

        let request = VNDetectBarcodesRequest()
        request.symbologies = [.qr]
        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        try handler.perform([request])
        guard let payload = request.results?.compactMap({ $0.payloadStringValue }).first else {
            throw DecodeError.noQRCode
        }
        return payload
    }
}

struct QRCodeCameraPreview: NSViewRepresentable {
    let onCode: (String) -> Void
    let onStatus: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onCode: onCode, onStatus: onStatus)
    }

    func makeNSView(context: Context) -> QRCodePreviewNSView {
        let view = QRCodePreviewNSView()
        context.coordinator.attach(to: view)
        return view
    }

    func updateNSView(_ nsView: QRCodePreviewNSView, context: Context) {}

    static func dismantleNSView(_ nsView: QRCodePreviewNSView, coordinator: Coordinator) {
        coordinator.stop()
    }

    final class Coordinator: NSObject, AVCaptureMetadataOutputObjectsDelegate, AVCaptureVideoDataOutputSampleBufferDelegate {
        private let session = AVCaptureSession()
        private let sessionQueue = DispatchQueue(label: "inkMacintosh.qr-camera-session")
        private let onCode: (String) -> Void
        private let onStatus: (String) -> Void
        private weak var previewView: QRCodePreviewNSView?
        private var isConfigured = false
        private var didDeliverCode = false
        private var usesMetadataOutput = false
        private var lastVisionScanTime: TimeInterval = 0
        private var didReportVisionError = false

        init(onCode: @escaping (String) -> Void, onStatus: @escaping (String) -> Void) {
            self.onCode = onCode
            self.onStatus = onStatus
        }

        func attach(to view: QRCodePreviewNSView) {
            previewView = view
            view.captureLayer = AVCaptureVideoPreviewLayer(session: session)
            view.captureLayer?.videoGravity = .resizeAspectFill
            start()
        }

        func start() {
            switch AVCaptureDevice.authorizationStatus(for: .video) {
            case .authorized:
                configureAndStart()
            case .notDetermined:
                publishStatus("正在请求摄像头权限…")
                AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                    guard let self else { return }
                    if granted {
                        self.configureAndStart()
                    } else {
                        self.publishStatus("摄像头权限未开启，请在系统设置中允许 ink Macintosh 使用摄像头")
                    }
                }
            case .denied, .restricted:
                publishStatus("摄像头权限未开启，请在系统设置中允许 ink Macintosh 使用摄像头")
            @unknown default:
                publishStatus("无法确认摄像头权限")
            }
        }

        func stop() {
            sessionQueue.async { [session] in
                if session.isRunning { session.stopRunning() }
            }
        }

        func metadataOutput(
            _ output: AVCaptureMetadataOutput,
            didOutput metadataObjects: [AVMetadataObject],
            from connection: AVCaptureConnection
        ) {
            guard !didDeliverCode else { return }
            for object in metadataObjects {
                guard let readable = object as? AVMetadataMachineReadableCodeObject,
                      readable.type == .qr,
                      let value = readable.stringValue,
                      !value.isEmpty else { continue }
                deliverCode(value)
                return
            }
        }

        func captureOutput(
            _ output: AVCaptureOutput,
            didOutput sampleBuffer: CMSampleBuffer,
            from connection: AVCaptureConnection
        ) {
            guard !didDeliverCode else { return }

            // Some macOS cameras expose no QR-capable AVCaptureMetadataOutput
            // (and macOS 27 throws if an unsupported type is assigned). In
            // that case the video-output path keeps scanning without touching
            // metadataObjectTypes.
            let now = Date.timeIntervalSinceReferenceDate
            guard now - lastVisionScanTime >= 0.18 else { return }
            lastVisionScanTime = now

            guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
            let request = VNDetectBarcodesRequest()
            request.symbologies = [.qr]

            do {
                let handler = VNImageRequestHandler(
                    cvPixelBuffer: pixelBuffer,
                    orientation: .up,
                    options: [:]
                )
                try handler.perform([request])
                guard let value = request.results?.compactMap({ $0.payloadStringValue }).first,
                      !value.isEmpty else { return }
                deliverCode(value)
            } catch {
                guard !didReportVisionError else { return }
                didReportVisionError = true
                publishStatus("系统无法启动二维码识别，请重试或使用“从图片识别”")
            }
        }

        private func deliverCode(_ value: String) {
            guard !didDeliverCode else { return }
            didDeliverCode = true
            if session.isRunning {
                session.stopRunning()
            }
            DispatchQueue.main.async { [onCode] in
                onCode(value)
            }
        }

        private func configureAndStart() {
            sessionQueue.async { [weak self] in
                guard let self else { return }
                if !self.isConfigured {
                    self.session.beginConfiguration()
                    self.session.sessionPreset = .high

                    guard let device = AVCaptureDevice.default(for: .video),
                          let input = try? AVCaptureDeviceInput(device: device),
                          self.session.canAddInput(input) else {
                        self.session.commitConfiguration()
                        self.publishStatus("没有找到可用的摄像头")
                        return
                    }
                    self.session.addInput(input)

                    self.usesMetadataOutput = false
                    let metadataOutput = AVCaptureMetadataOutput()
                    if self.session.canAddOutput(metadataOutput) {
                        self.session.addOutput(metadataOutput)

                        // AVCaptureMetadataOutput.metadataObjectTypes throws an
                        // Objective-C exception for unsupported types. Always
                        // check the camera's advertised capabilities first.
                        if metadataOutput.availableMetadataObjectTypes.contains(.qr) {
                            metadataOutput.setMetadataObjectsDelegate(self, queue: self.sessionQueue)
                            metadataOutput.metadataObjectTypes = [.qr]
                            self.usesMetadataOutput = true
                        } else {
                            self.session.removeOutput(metadataOutput)
                        }
                    }

                    if !self.usesMetadataOutput {
                        let videoOutput = AVCaptureVideoDataOutput()
                        videoOutput.alwaysDiscardsLateVideoFrames = true
                        guard self.session.canAddOutput(videoOutput) else {
                            self.session.commitConfiguration()
                            self.publishStatus("摄像头不支持二维码识别")
                            return
                        }
                        self.session.addOutput(videoOutput)
                        videoOutput.setSampleBufferDelegate(self, queue: self.sessionQueue)
                    }

                    self.session.commitConfiguration()
                    self.isConfigured = true
                }

                self.session.startRunning()
                self.publishStatus(self.usesMetadataOutput ? "请将设备配对二维码放入取景框内" : "请将设备配对二维码放入取景框内（兼容识别模式）")
            }
        }

        private func publishStatus(_ message: String) {
            DispatchQueue.main.async { [onStatus] in
                onStatus(message)
            }
        }
    }
}

final class QRCodePreviewNSView: NSView {
    var captureLayer: AVCaptureVideoPreviewLayer? {
        didSet {
            wantsLayer = true
            layer = captureLayer
            needsLayout = true
        }
    }

    override func layout() {
        super.layout()
        captureLayer?.frame = bounds
    }
}

struct QRCodeScannerSheet: View {
    @ObservedObject var model: AppModel
    let onCode: (String) -> Void
    @Environment(\.dismiss) private var dismiss

    private let accent = Color(red: 0.80, green: 0.30, blue: 0.12)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("扫描设备二维码", systemImage: "qrcode.viewfinder")
                    .font(.title3.weight(.bold))
                Spacer()
                Button("取消") { dismiss() }
            }

            ZStack {
                QRCodeCameraPreview(
                    onCode: { payload in
                        onCode(payload)
                        dismiss()
                    },
                    onStatus: { message in
                        model.pairingScanMessage = message
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(accent, style: StrokeStyle(lineWidth: 3, dash: [10, 7]))
                    .padding(34)
                    .allowsHitTesting(false)
            }
            .frame(width: 520, height: 340)
            .background(Color.black)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

            if let status = model.pairingScanMessage, !status.isEmpty {
                Text(status)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(status.contains("权限") || status.contains("没有") || status.contains("不支持") ? accent : .secondary)
            } else {
                Text("请将设备配对二维码放入取景框内")
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Text("二维码可以来自 AirPage 配对页，识别后会自动填写 16 位设备 ID；如果内容包含 X3 / X4，也会自动选择设备型号。")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(22)
        .frame(width: 570)
        .tint(accent)
    }
}
