import ARKit

/// STAGE 2 STUB. Receives every ARFrame from the ARKit session. A later stage will JPEG-encode `frame.capturedImage`
/// (a YCbCr CVPixelBuffer in the sensor's landscape orientation) at about 10 to 15 fps and send it, together with
/// `frame.timestamp` and the camera pose, over a WebSocket to the laptop. Stage 1 sends nothing.
final class CameraFrameUploader {
    func offer(_ frame: ARFrame) {}
}
