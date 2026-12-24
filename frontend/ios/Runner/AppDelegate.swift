import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var introAudioSession: (
    AVAudioSession.Category, AVAudioSession.Mode, AVAudioSession.CategoryOptions
  )?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // The country in Settings > General > Language & Region > Region, for the
    // client's "From" in the team's dashboard. No permission is needed.
    FlutterMethodChannel(
      name: "clicksone.device/region",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler { call, result in
      guard call.method == "country" else {
        result(FlutterMethodNotImplemented)
        return
      }
      if #available(iOS 16, *) {
        result(Locale.current.region?.identifier)
      } else {
        result(Locale.current.regionCode)
      }
    }
    let channel = FlutterMethodChannel(
      name: "clicksone.apex_intro/audio",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else {
        result(FlutterMethodNotImplemented)
        return
      }
      let session = AVAudioSession.sharedInstance()
      do {
        switch call.method {
        case "capture":
          self.introAudioSession = (session.category, session.mode, session.categoryOptions)
        case "respectSilentSwitch":
          try session.setCategory(.ambient, mode: .default, options: [])
        case "restore":
          if let (category, mode, options) = self.introAudioSession {
            self.introAudioSession = nil
            try session.setCategory(category, mode: mode, options: options)
          }
        default:
          result(FlutterMethodNotImplemented)
          return
        }
        result(nil)
      } catch {
        result(FlutterError(code: "intro_audio", message: error.localizedDescription, details: nil))
      }
    }
  }
}
