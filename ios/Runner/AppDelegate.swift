import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// The `retrail/audio` channel, kept for the life of the engine.
  private var audioChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "LiveActivityBridge") {
      LiveActivityBridge.register(with: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "RetrailAudio") {
      audioChannel = Self.registerAudioChannel(with: registrar)
    }
  }

  /// `releaseAudioSession` deactivates the shared audio session and tells the
  /// other apps, so music ducked by a spoken clip comes back (#209):
  /// audioplayers_darwin 6.5.0 never deactivates it itself. The next clip
  /// activates it again. Runs off the main thread, as deactivating can block.
  private static func registerAudioChannel(
    with registrar: FlutterPluginRegistrar
  ) -> FlutterMethodChannel {
    let channel = FlutterMethodChannel(
      name: "retrail/audio", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { call, result in
      guard call.method == "releaseAudioSession" else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        var failure: FlutterError?
        do {
          try AVAudioSession.sharedInstance().setActive(
            false, options: .notifyOthersOnDeactivation)
        } catch {
          // Deactivating stops audio that is still running and then reports
          // isBusy, so the Dart side never releases while a clip plays
          // (AudioSessionRelease tokens); an error here is only logged.
          failure = FlutterError(
            code: "audio_session", message: error.localizedDescription, details: nil)
        }
        DispatchQueue.main.async { result(failure) }
      }
    }
    return channel
  }
}
