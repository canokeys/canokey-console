import CoreHaptics
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let scanHaptics = ScanHaptics()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let channel = FlutterMethodChannel(
      name: "org.canokeys.console/nfcHaptics",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [scanHaptics] call, result in
      switch call.method {
      case "start": scanHaptics.start()
      case "stop": scanHaptics.stop()
      default: return result(FlutterMethodNotImplemented)
      }
      result(nil)
    }
    NotificationCenter.default.addObserver(
      scanHaptics, selector: #selector(ScanHaptics.stop),
      name: UIApplication.didEnterBackgroundNotification, object: nil
    )
  }
}

@MainActor
private final class ScanHaptics: NSObject {
  private var engine: CHHapticEngine?
  private var player: CHHapticPatternPlayer?

  func start() {
    guard UIApplication.shared.applicationState != .background,
          CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
    stop()
    guard let engine = try? CHHapticEngine() else { return }
    engine.playsHapticsOnly = true
    engine.isAutoShutdownEnabled = true
    self.engine = engine
    Task {
      guard self.engine === engine else { return }
      do {
        try await engine.start()
        // A quick scan may finish while the engine is starting.
        guard self.engine === engine else {
          try? await engine.stop()
          return
        }
        let player = try engine.makePlayer(with: pattern())
        self.player = player
        try player.start(atTime: CHHapticTimeImmediate)
      } catch {
        if self.engine === engine { stop() }
        NSLog("NFC haptics unavailable: %@", error.localizedDescription)
      }
    }
  }

  private func pattern() throws -> CHHapticPattern {
    // A continuous event lasts at most 30 s. Bound feedback to one NFC session.
    let events = [0.0, 30.0].map { time in
      CHHapticEvent(
        eventType: .hapticContinuous,
        parameters: [
          CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.4),
          CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.2),
        ],
        relativeTime: time, duration: 30
      )
    }
    return try CHHapticPattern(events: events, parameters: [])
  }

  @objc func stop() {
    try? player?.stop(atTime: CHHapticTimeImmediate)
    player = nil
    engine?.stop(completionHandler: nil)
    engine = nil
  }
}
