import SceneKit
import SwiftUI
import UIKit

/// The ROBOTTINO in the middle of the app: the same model and the same animations as on the Mac
/// (HUD/Robot). It follows the state and the real voice level, looks at the finger that touches it, and a
/// tap is a pat, or a stop while AL-76 is busy.
struct RobotView: UIViewRepresentable {
    @ObservedObject var assistant: Assistant

    /// Copied into the app at build time from the Mac's own folder; without it the app shows the sphere.
    static let modelURL = Bundle.main.url(forResource: "scene", withExtension: "gltf", subdirectory: "Companion")
    static let credit = "Modello 3D: «Mini Robot» di Onur (sketchfab.com/onurpearl), licenza CC BY 4.0."

    func makeUIView(context: Context) -> RobotStage { RobotStage(assistant: assistant) }
    func updateUIView(_ view: RobotStage, context: Context) {}
    static func dismantleUIView(_ view: RobotStage, coordinator: ()) { view.end() }
}

/// How the robottino is dressed, as in Impostazioni › Robottino on the Mac.
enum RobotLook {
    static let changed = Notification.Name("robotLook")
    private static func read(_ name: String) -> Bool { UserDefaults.standard.object(forKey: name) as? Bool ?? true }
    static var antenna: Bool { read("robotAntenna") }
    static var cape: Bool { read("robotCape") }
}

@MainActor
final class RobotStage: UIView {
    private weak var assistant: Assistant?
    private let scnView = SCNView()
    private let loading = UIActivityIndicatorView(style: .large)
    private var robot: RobotKit.Robot?
    private var link: CADisplayLink?
    private let start = CACurrentMediaTime()
    private var voice: CGFloat = 0
    private var gazeUntil: CFTimeInterval = 0
    private var lastMood = RobotKit.Mood.idle

    init(assistant: Assistant) {
        self.assistant = assistant
        super.init(frame: .zero)
        backgroundColor = .clear
        scnView.backgroundColor = .clear
        scnView.isOpaque = false
        scnView.antialiasingMode = .multisampling4X
        scnView.preferredFramesPerSecond = 30
        scnView.isUserInteractionEnabled = false
        addSubview(scnView)
        loading.color = UIColor(HUD.cyan)
        loading.startAnimating()
        addSubview(loading)
        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
        let finger = UIPanGestureRecognizer(target: self, action: #selector(followed(_:)))
        finger.maximumNumberOfTouches = 1
        addGestureRecognizer(finger)
        isAccessibilityElement = true
        accessibilityLabel = "Robottino: tocca per fermare AL-76"
        accessibilityTraits = .button
        NotificationCenter.default.addObserver(self, selector: #selector(dress), name: RobotLook.changed, object: nil)
        load()
    }

    required init?(coder: NSCoder) { fatalError() }

    private func load() {
        guard let url = RobotView.modelURL else { return }
        // Reading the model takes a moment: the app stays usable meanwhile.
        DispatchQueue.global(qos: .userInitiated).async {
            let made = Result { try RobotKit.makeScene(model: url) }
            DispatchQueue.main.async {
                self.loading.stopAnimating()
                switch made {
                case .success(let (scene, robot, camera)):
                    self.robot = robot
                    self.dress()
                    self.scnView.scene = scene
                    self.scnView.pointOfView = camera
                    self.scnView.isPlaying = true
                case .failure(let error):
                    Diagnostics.log("robottino: modello non caricato (\(error))")
                }
            }
        }
    }

    @objc private func dress() {
        robot?.outfit.antenna = RobotLook.antenna
        robot?.outfit.cape = RobotLook.cape
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scnView.frame = bounds
        loading.center = CGPoint(x: bounds.midX, y: bounds.midY)
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        link?.invalidate()
        link = nil
        guard window != nil else { return }
        let link = CADisplayLink(target: FrameTarget(self), selector: #selector(FrameTarget.frame))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 20, maximum: 30, preferred: 30)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func end() {
        link?.invalidate()
        link = nil
        scnView.isPlaying = false
        scnView.scene = nil
    }

    // MARK: Touch

    @objc private func tapped() {
        guard let assistant else { return }
        if assistant.isBusy || assistant.talking {
            assistant.stop()
        } else {
            robot?.poke = time
            UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        }
    }

    /// The finger is what the mouse is on the Mac: the robottino looks at it.
    @objc private func followed(_ gesture: UIPanGestureRecognizer) {
        let point = gesture.location(in: self)
        robot?.gaze = CGPoint(x: point.x - bounds.midX, y: bounds.height * 0.3 - point.y)
        gazeUntil = CACurrentMediaTime() + 1.5
    }

    // MARK: Every frame

    private var time: CGFloat { CGFloat(CACurrentMediaTime() - start) }

    fileprivate func frame() {
        guard let assistant, let robot else { return }
        let t = time
        let mood: RobotKit.Mood
        switch assistant.state {
        case .listening: mood = .listen
        case .transcribing, .thinking, .acting, .booting: mood = .think
        case .speaking: mood = .speak
        case .error: mood = .error
        case .idle: mood = .idle
        }
        if lastMood == .idle, mood == .listen { robot.startle(at: t) }
        lastMood = mood
        // Quick to open the mouth, slower to close it.
        let heard = CGFloat(assistant.levels.voice)
        voice += (heard - voice) * (heard > voice ? 0.6 : 0.25)
        if CACurrentMediaTime() > gazeUntil { robot.gaze = nil }
        robot.focus = assistant.focusProgress.map { CGFloat($0) }
        robot.update(t: t, mood: mood, level: mood == .speak ? voice : 0)
    }
}

/// A display link keeps its target alive: this one does not keep the view.
private final class FrameTarget: NSObject {
    private weak var stage: RobotStage?
    init(_ stage: RobotStage) { self.stage = stage }

    @MainActor @objc func frame() { stage?.frame() }
}
