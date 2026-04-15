//
//  ImmersiveView.swift
//  CollisionEvent
//
//  Created by blueken on 2026/04/14.
//

import SwiftUI
import RealityKit
import RealityKitContent
import ARKit

extension SIMD4 where Scalar: SIMDScalar {
    var position: SIMD3<Scalar> {
        get {
            return SIMD3<Scalar>(x, y, z)
        }
        set {
            self.x = newValue.x
            self.y = newValue.y
            self.z = newValue.z
        }
    }
}

extension simd_float4x4 {
    var position: simd_float3 {
        get {
            return columns.3.position
        }
        set {
            columns.3.position = newValue
        }
    }
}

struct ImmersiveView: View {
    // 購読を保持するための変数
    @State private var subscriptions: [EventSubscription] = []
    @State var session = ARKitSession()
    @State var handTracking = HandTrackingProvider()
    @State var latestRightIndexFingerPos: SIMD3<Float> = .init()
    @State var latestLeftIndexFingerPos: SIMD3<Float> = .init()
    
    @State var sensor = Entity()

    var body: some View {
        RealityView { content in
            do {
                let scene = try await Entity(named: "Immersive", in: realityKitContentBundle)
                
                // --- 1. センサー（右手）の設定 ---
                guard let sensorModel = scene.findEntity(named: "Sphere") else { return }
                sensor = sensorModel
                sensor.name = "Sensor"
                // 手に追従させるため、PhysicsBodyはKinematic、CollisionはTriggerに設定
                sensor.components.set(CollisionComponent(
                    shapes: [.generateSphere(radius: 0.05)],
                    mode: .trigger,
                    filter: .sensor
                ))
                content.add(sensor)
                
                // --- 2. ターゲットの設定 ---
                guard let target = scene.findEntity(named: "Cube") else { return }
                target.name = "Target"
                target.position = [0, 1.5, -0.8] // 目の前に配置
                target.components.set(CollisionComponent(shapes: [.generateSphere(radius: 0.1)]))
                target.components.set(PhysicsBodyComponent(mode: .kinematic))
                content.add(target)
                
                // --- 4. 【重要】イベント購読の保持 ---
                // content.subscribe を store(in: &subscriptions) で保持します
                let beganSub = content.subscribe(to: CollisionEvents.Began.self) { event in
                    print("💥 Collision Began: \(event.entityA.name) and \(event.entityB.name)")
                }
                subscriptions.append(beganSub)
                
                let endSub = content.subscribe(to: CollisionEvents.Ended.self) { event in
                    print("🏳️ Collision Ended")
                }
                subscriptions.append(endSub)
                
            } catch {
                print("error: \(error)")
            }
        }
        .task {
            do {
                try await session.run([handTracking])
                
                await processHandUpdates()
            } catch {
                print("Failed to start session: \(error)")
            }
        }
    }

    @MainActor
    func processHandUpdates() async {
        for await update in handTracking.anchorUpdates {
            switch update.event {
            case .updated:
                let anchor = update.anchor
                
                guard anchor.isTracked else { continue }
                
                let fingerTipIndex = anchor.handSkeleton?.joint(.indexFingerTip)
                let originFromWrist = anchor.originFromAnchorTransform
                let wristFromIndex = fingerTipIndex?.anchorFromJointTransform
                let originFromIndex = originFromWrist * wristFromIndex!
                
                if anchor.chirality == .left {
                    let leftHandAnchor = anchor
                    guard let handSkeletonAnchorTransform = leftHandAnchor.handSkeleton?.joint(.indexFingerTip).anchorFromJointTransform else { return }
                    latestLeftIndexFingerPos = (leftHandAnchor.originFromAnchorTransform * handSkeletonAnchorTransform).position
                    sensor.setTransformMatrix(originFromIndex, relativeTo: nil)
                } else if anchor.chirality == .right {
                    let rightHandAnchor = anchor
                    guard let handSkeletonAnchorTransform = rightHandAnchor.handSkeleton?.joint(.indexFingerTip).anchorFromJointTransform else { return }
                    latestRightIndexFingerPos = (rightHandAnchor.originFromAnchorTransform * handSkeletonAnchorTransform).position
                }
            default:
                break
            }
        }
    }
}

#Preview(immersionStyle: .mixed) {
    ImmersiveView()
        .environment(AppModel())
}
