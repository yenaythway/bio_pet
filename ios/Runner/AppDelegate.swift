import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let deviceChannel = FlutterMethodChannel(
      name: "bio_pet/device",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    deviceChannel.setMethodCallHandler { call, result in
      switch call.method {
      case "isCameraAvailable":
        result(
          UIImagePickerController.isSourceTypeAvailable(.camera) &&
            UIImagePickerController.isCameraDeviceAvailable(.rear)
        )
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}
