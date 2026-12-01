import Flutter
import UIKit
import open_file_handler

class SceneDelegate: FlutterSceneDelegate {

  // A GPX file opened with Retrail (#169): handed to the Dart side, which reads
  // it with a size limit. Files opened in place are never copied or deleted.
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    if let context = connectionOptions.urlContexts.first {
      OpenFileHandlerPlugin.handleOpenURI(context, alwaysCopy: false)
    }
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    if let context = URLContexts.first {
      OpenFileHandlerPlugin.handleOpenURI(context, alwaysCopy: false)
    }
  }
}
