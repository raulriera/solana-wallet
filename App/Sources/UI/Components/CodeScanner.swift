import AVFoundation
import SwiftUI
import Vision
import VisionKit

/// Shows the camera's live video and reports the payload of the QR code that it finds.
struct CodeScanner: UIViewControllerRepresentable {
    /// Whether the camera scans.
    let isScanning: Bool
    /// The payload of the last QR code that the camera found, or `nil` before one.
    @Binding var payload: String?
    /// Whether the camera can scan; the scanner sets it to `false` when the camera becomes unavailable.
    @Binding var isAvailable: Bool

    /// Whether the device can scan and the person allows the camera.
    @MainActor static var canScan: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    /// Asks the person for the camera the first time, on a device that can scan.
    ///
    /// - Returns: Whether the camera can scan.
    @MainActor static func requestAccess() async -> Bool {
        guard DataScannerViewController.isSupported,
            AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined
        else { return canScan }
        _ = await AVCaptureDevice.requestAccess(for: .video)
        return canScan
    }

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(recognizedDataTypes: [.barcode(symbologies: [.qr])],
                                                isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        return scanner
    }

    func updateUIViewController(_ scanner: DataScannerViewController, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        if isScanning, !scanner.isScanning, !coordinator.isStarting {
            coordinator.isStarting = true
            Task { @MainActor in
                defer { coordinator.isStarting = false }
                do {
                    try scanner.startScanning()
                } catch {
                    isAvailable = false
                }
            }
        } else if !isScanning, scanner.isScanning {
            scanner.stopScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    /// Reports the scanner's found QR codes and its loss of the camera.
    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: CodeScanner
        /// Whether a start of scanning waits to run.
        var isStarting = false

        /// Creates a coordinator for a scanner.
        ///
        /// - Parameter parent: The scanner that the coordinator reports for.
        init(parent: CodeScanner) {
            self.parent = parent
        }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            for case .barcode(let barcode) in addedItems {
                guard let payload = barcode.payloadStringValue else { continue }
                parent.payload = payload
                return
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            parent.isAvailable = false
        }
    }
}
