import Flutter
import UIKit
import open_file_handler

class SceneDelegate: FlutterSceneDelegate {

  // A GPX file opened with Retrail (#169): handed to the Dart side, which reads
  // it with a size limit. Files opened in place are never copied or deleted.
  // Only file URLs: `retrail://ride` (the Live Activity tap) is not a file.
  // A file not opened in place is copied by the plugin without a limit (#171).
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let context = connectionOptions.urlContexts.first(where: { $0.url.isFileURL }) {
      OpenFileHandlerPlugin.handleOpenURI(context, alwaysCopy: false)
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    if let context = URLContexts.first(where: { $0.url.isFileURL }) {
      OpenFileHandlerPlugin.handleOpenURI(context, alwaysCopy: false)
    }
  }
}
