import AVFoundation
import SwiftUI
import Vision
import VisionKit

/// Shows the camera's live video and reports the payload of the QR code that it finds.
struct CodeScanner: UIViewControllerRepresentable {
    /// Whether the camera can scan.
    enum Availability {
        /// The device can scan, and the person allows the camera.
        case available
        /// The device can scan, but the person hasn't been asked for the camera yet.
        case needsAccess
        /// The device can't scan, or the person doesn't allow the camera.
        case unavailable
    }

    /// Whether the camera scans.
    let isScanning: Bool
    /// The payload of the QR code in the camera's view, kept while scanning pauses, or `nil` without one.
    @Binding var payload: String?
    /// Whether the camera can scan, which the scanner sets to ``Availability/unavailable`` when the camera becomes
    /// unavailable.
    @Binding var availability: Availability

    /// Whether this device's camera can scan.
    @MainActor static var availability: Availability {
        guard DataScannerViewController.isSupported else { return .unavailable }
        if AVCaptureDevice.authorizationStatus(for: .video) == .notDetermined { return .needsAccess }
        return DataScannerViewController.isAvailable ? .available : .unavailable
    }

    /// Asks the person for the camera.
    ///
    /// - Returns: Whether the camera can scan after the person answers.
    @MainActor static func requestAccess() async -> Availability {
        _ = await AVCaptureDevice.requestAccess(for: .video)
        return availability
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
        if isScanning, !scanner.isScanning, coordinator.starting == nil {
            coordinator.starting = Task { @MainActor in
                defer { coordinator.starting = nil }
                guard !Task.isCancelled, coordinator.parent.isScanning else { return }
                do {
                    try scanner.startScanning()
                } catch {
                    availability = .unavailable
                }
            }
        } else if !isScanning, scanner.isScanning {
            scanner.stopScanning()
        }
    }

    static func dismantleUIViewController(_ scanner: DataScannerViewController, coordinator: Coordinator) {
        coordinator.starting?.cancel()
        scanner.stopScanning()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    /// Reports the scanner's found QR codes and its loss of the camera.
    @MainActor
    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        var parent: CodeScanner
        /// The start of scanning that waits to run, or `nil` when none waits.
        var starting: Task<Void, Never>?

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

        func dataScanner(_ dataScanner: DataScannerViewController, didRemove removedItems: [RecognizedItem],
                         allItems: [RecognizedItem]) {
            guard parent.isScanning else { return }
            for case .barcode(let barcode) in removedItems where barcode.payloadStringValue == parent.payload {
                parent.payload = nil
                return
            }
        }

        func dataScanner(_ dataScanner: DataScannerViewController,
                         becameUnavailableWithError error: DataScannerViewController.ScanningUnavailable) {
            parent.availability = .unavailable
        }
    }
}
