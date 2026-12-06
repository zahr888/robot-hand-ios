import ARKit
import AVFoundation
import SwiftUI
import UIKit

/// Runs the ARKit world-tracking session (no camera picture is shown), feeds the SceneKit test room and the web page, and keeps the HUD numbers.
final class ARModel: NSObject, ObservableObject, ARSessionDelegate {
    @Published var stateText = "Starting"
    @Published var stateColor = Color.gray
    @Published var reasonText = "-"
    @Published var position = SIMD3<Float>(0, 0, 0)
    @Published var distance: Float = 0
    @Published var fps = 0
    @Published var formatText = "-"
    @Published var markText = "No marks yet"
    /// A blocking problem to show (camera denied, ARKit failed, not supported).
    @Published var problem: String?
    @Published var problemNeedsSettings = false

    let session = ARSession()
    let room = RoomScene()
    private let web: WebHost
    private let uploader = CameraFrameUploader()
    private var running = false
    private var interrupted = false
    private var start: SIMD3<Float>?
    private var marks: [SIMD3<Float>] = []
    private var fpsWindowStart: TimeInterval = 0
    private var fpsCount = 0
    private var fpsNow = 0
    private var lastHud: TimeInterval = 0

    init(web: WebHost) {
        self.web = web
        super.init()
        session.delegate = self
    }

    /// Call at launch and whenever the app becomes active again. Does nothing while the session runs.
    func startIfNeeded() {
        let auth = AVCaptureDevice.authorizationStatus(for: .video)
        if auth == .denied || auth == .restricted {
            problem = "Camera access is off, and ARKit cannot track without it. Turn it on in Settings > Robot Hand > Camera, then open the app again."
            problemNeedsSettings = true
            return
        }
        if !running { run(reset: true) }
    }

    /// `reset`: forget the tracking map, the start point and the marks.
    func run(reset: Bool) {
        guard ARWorldTrackingConfiguration.isSupported else {
            problem = "This device does not support ARKit world tracking."
            return
        }
        let config = ARWorldTrackingConfiguration()
        config.worldAlignment = .gravity
        config.planeDetection = []
        config.isAutoFocusEnabled = true
        // Lowest resolution that still runs at 60 fps, on the wide back camera (not the ultra-wide); else the default format.
        let formats = ARWorldTrackingConfiguration.supportedVideoFormats.filter { format in
            if #available(iOS 14.5, *) { return format.framesPerSecond >= 60 && format.captureDeviceType == .builtInWideAngleCamera }
            return format.framesPerSecond >= 60
        }
        if let best = formats.min(by: { $0.imageResolution.width * $0.imageResolution.height < $1.imageResolution.width * $1.imageResolution.height }) {
            config.videoFormat = best
        }
        let f = config.videoFormat
        formatText = "\(Int(f.imageResolution.width))x\(Int(f.imageResolution.height)) @ \(f.framesPerSecond) fps"

        problem = nil
        problemNeedsSettings = false
        var options: ARSession.RunOptions = []
        if reset {
            options = [.resetTracking, .removeExistingAnchors]
            start = nil
            marks = []
            distance = 0
            markText = "No marks yet"
        }
        session.run(config, options: options)
        running = true
    }

    func mark() {
        marks.append(position)
        if marks.count < 2 {
            markText = "Mark 1 set. Walk, then press Mark again."
        } else {
            let gap = simd_distance(marks[marks.count - 1], marks[marks.count - 2])
            markText = String(format: "%d marks, last gap %.3f m", marks.count, gap)
        }
    }

    private func interfaceOrientation() -> UIInterfaceOrientation {
        let scene = UIApplication.shared.connectedScenes.first { $0 is UIWindowScene } as? UIWindowScene
        return scene?.interfaceOrientation ?? .portrait
    }

    // MARK: ARSessionDelegate

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        let cam = frame.camera
        let orientation = interfaceOrientation()
        // The camera as a three.js-style camera would sit: looks down -z, y up on the screen, whatever way the phone is held.
        let world = simd_inverse(cam.viewMatrix(for: orientation))
        let p = SIMD3<Float>(world.columns.3.x, world.columns.3.y, world.columns.3.z)
        if start == nil { start = p }

        room.update(world: world, camera: cam, orientation: orientation)
        uploader.offer(frame)

        var state = "normal"
        var reason = ""
        switch cam.trackingState {
        case .normal:
            break
        case .notAvailable:
            state = "notAvailable"
        case .limited(let r):
            state = "limited"
            switch r {
            case .initializing: reason = "initializing"
            case .excessiveMotion: reason = "excessiveMotion"
            case .insufficientFeatures: reason = "insufficientFeatures"
            case .relocalizing: reason = "relocalizing"
            @unknown default: reason = "unknown"
            }
        }

        let now = frame.timestamp
        fpsCount += 1
        if fpsWindowStart == 0 { fpsWindowStart = now }
        if now - fpsWindowStart >= 1 {
            fpsNow = Int((Double(fpsCount) / (now - fpsWindowStart)).rounded())
            fpsCount = 0
            fpsWindowStart = now
        }

        if web.visible {
            let q = simd_quatf(world)
            // frame.timestamp counts from device boot; wallMs is the same instant on the Date.now() clock.
            let wallMs = (Date().timeIntervalSince1970 - (ProcessInfo.processInfo.systemUptime - now)) * 1000
            let js = String(
                format: "window.__arkit={t:%.4f,wallMs:%.0f,p:[%.4f,%.4f,%.4f],q:[%.5f,%.5f,%.5f,%.5f],state:\"%@\",reason:\"%@\",fps:%ld};window.dispatchEvent(new CustomEvent('arkitpose'));",
                now, wallMs, p.x, p.y, p.z, q.imag.x, q.imag.y, q.imag.z, q.real, state, reason, fpsNow
            )
            web.push(js, now: now)
        }

        // The HUD refreshes 10 times a second, not 60.
        if now - lastHud >= 0.1 {
            lastHud = now
            position = p
            distance = simd_distance(p, start ?? p)
            fps = fpsNow
            reasonText = reason.isEmpty ? "-" : reason
            if state == "normal" {
                stateText = "Normal"
                stateColor = Color.green
            } else if state == "limited" {
                stateText = "Limited"
                stateColor = Color.orange
            } else {
                stateText = "Not available"
                stateColor = Color.red
            }
            if interrupted {
                stateText = "Interrupted"
                stateColor = Color.red
            }
        }
    }

    func session(_ session: ARSession, didFailWithError error: Error) {
        running = false
        if let ar = error as? ARError, ar.code == .cameraUnauthorized {
            problem = "Camera access was denied, and ARKit cannot track without it. Turn it on in Settings > Robot Hand > Camera."
            problemNeedsSettings = true
        } else {
            problem = "ARKit stopped: \(error.localizedDescription)"
            problemNeedsSettings = false
        }
    }

    func sessionWasInterrupted(_ session: ARSession) {
        interrupted = true
        stateText = "Interrupted"
        stateColor = Color.red
        reasonText = "camera unavailable"
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        interrupted = false
    }

    func sessionShouldAttemptRelocalization(_ session: ARSession) -> Bool {
        true
    }
}
