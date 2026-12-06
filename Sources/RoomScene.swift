import ARKit
import SceneKit
import SwiftUI
import UIKit

/// The dark test room seen through the ARKit camera pose: floor grid, a 2 m x 2 m square around the start point, a few cubes.
/// World axes: y up, the start point is the origin, the start heading looks down -z. All distances in metres.
final class RoomScene {
    /// Assumed height of the floor under the start point (the phone is held about this high). A guess: no plane detection runs.
    static let floorY: Float = -1.3

    let scene = SCNScene()
    let cameraNode = SCNNode()
    /// Size of the SceneKit view, set by RoomView on layout.
    var viewport = CGSize.zero

    init() {
        scene.background.contents = UIColor(white: 0.05, alpha: 1)
        cameraNode.camera = SCNCamera()
        scene.rootNode.addChildNode(cameraNode)

        let ambient = SCNNode()
        ambient.light = SCNLight()
        ambient.light?.type = .ambient
        ambient.light?.intensity = 500
        scene.rootNode.addChildNode(ambient)
        let sun = SCNNode()
        sun.light = SCNLight()
        sun.light?.type = .directional
        sun.eulerAngles = SCNVector3(-0.9, 0.5, 0)
        scene.rootNode.addChildNode(sun)

        let y = RoomScene.floorY
        var grid: [(SCNVector3, SCNVector3)] = []
        for i in -6...6 {
            let f = Float(i)
            grid.append((SCNVector3(f, y, -6), SCNVector3(f, y, 6)))
            grid.append((SCNVector3(-6, y, f), SCNVector3(6, y, f)))
        }
        scene.rootNode.addChildNode(lines(grid, UIColor(white: 0.3, alpha: 1)))

        let square: [(SCNVector3, SCNVector3)] = [
            (SCNVector3(-1, y, -1), SCNVector3(1, y, -1)), (SCNVector3(1, y, -1), SCNVector3(1, y, 1)),
            (SCNVector3(1, y, 1), SCNVector3(-1, y, 1)), (SCNVector3(-1, y, 1), SCNVector3(-1, y, -1)),
        ]
        scene.rootNode.addChildNode(lines(square, UIColor.orange))

        // Axes at the start point: x red, y green, z blue (0.5 m).
        scene.rootNode.addChildNode(lines([(SCNVector3(0, 0, 0), SCNVector3(0.5, 0, 0))], .red))
        scene.rootNode.addChildNode(lines([(SCNVector3(0, 0, 0), SCNVector3(0, 0.5, 0))], .green))
        scene.rootNode.addChildNode(lines([(SCNVector3(0, 0, 0), SCNVector3(0, 0, 0.5))], .blue))

        // 20 cm cubes. Ahead is -z.
        addCube(0, 0, -1, .systemRed)          // 1 m ahead, at start height
        addCube(1, -0.5, -2, .systemGreen)     // 1 m right, 2 m ahead, 0.5 m lower
        addCube(-1, 0.3, -1.5, .systemBlue)    // 1 m left, 1.5 m ahead, 0.3 m higher
        addCube(0, y + 0.1, 1, .systemYellow)  // 1 m behind, on the assumed floor
    }

    private func addCube(_ x: Float, _ y: Float, _ z: Float, _ color: UIColor) {
        let box = SCNBox(width: 0.2, height: 0.2, length: 0.2, chamferRadius: 0)
        box.firstMaterial?.diffuse.contents = color
        let node = SCNNode(geometry: box)
        node.position = SCNVector3(x, y, z)
        scene.rootNode.addChildNode(node)
    }

    private func lines(_ segments: [(SCNVector3, SCNVector3)], _ color: UIColor) -> SCNNode {
        var vertices: [SCNVector3] = []
        var indices: [Int32] = []
        for (a, b) in segments {
            indices.append(Int32(vertices.count))
            indices.append(Int32(vertices.count + 1))
            vertices.append(a)
            vertices.append(b)
        }
        let geometry = SCNGeometry(
            sources: [SCNGeometrySource(vertices: vertices)],
            elements: [SCNGeometryElement(indices: indices, primitiveType: .line)]
        )
        let material = SCNMaterial()
        material.diffuse.contents = color
        material.lightingModel = .constant
        geometry.materials = [material]
        return SCNNode(geometry: geometry)
    }

    /// Moves the SceneKit camera to the ARKit camera. `world` is the display-oriented camera transform.
    func update(world: simd_float4x4, camera: ARCamera, orientation: UIInterfaceOrientation) {
        SCNTransaction.begin()
        SCNTransaction.disableActions = true
        cameraNode.simdTransform = world
        if viewport.width > 0, viewport.height > 0 {
            cameraNode.camera?.projectionTransform = SCNMatrix4(
                camera.projectionMatrix(for: orientation, viewportSize: viewport, zNear: 0.05, zFar: 60)
            )
        }
        SCNTransaction.commit()
    }
}

final class RoomView: SCNView {
    var onLayout: ((CGSize) -> Void)?
    override func layoutSubviews() {
        super.layoutSubviews()
        onLayout?(bounds.size)
    }
}

struct RoomSceneView: UIViewRepresentable {
    let room: RoomScene

    func makeUIView(context: Context) -> RoomView {
        let view = RoomView(frame: .zero, options: nil)
        view.scene = room.scene
        view.pointOfView = room.cameraNode
        view.backgroundColor = .black
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
        view.rendersContinuously = true
        view.onLayout = { size in room.viewport = size }
        return view
    }

    func updateUIView(_ uiView: RoomView, context: Context) {}
}
