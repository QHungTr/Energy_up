import Flutter
import UIKit
import UserNotifications
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var notificationChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "EnergyUpNativeBridge") else {
      return
    }

    // 1. Native iOS Local Notifications & OS Permission Prompt
    let channel = FlutterMethodChannel(
      name: "energyup/notifications",
      binaryMessenger: registrar.messenger()
    )
    self.notificationChannel = channel
    channel.setMethodCallHandler { call, result in
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "getPermission":
        center.getNotificationSettings { settings in
          let status: String
          switch settings.authorizationStatus {
          case .authorized, .provisional, .ephemeral:
            status = "granted"
          case .denied:
            status = "denied"
          case .notDetermined:
            status = "default"
          @unknown default:
            status = "default"
          }
          DispatchQueue.main.async {
            result(status)
          }
        }

      case "requestPermission":
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
          DispatchQueue.main.async {
            if granted {
              result("granted")
            } else {
              center.getNotificationSettings { settings in
                let status = settings.authorizationStatus == .notDetermined ? "default" : "denied"
                DispatchQueue.main.async {
                  result(status)
                }
              }
            }
          }
        }

      case "showNotification":
        guard let args = call.arguments as? [String: Any] else {
          result(false)
          return
        }
        let title = (args["title"] as? String) ?? "EnergyUp"
        let body = (args["body"] as? String) ?? ""
        let tag = (args["tag"] as? String) ?? UUID().uuidString

        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: tag, content: content, trigger: nil)
        center.add(request) { error in
          DispatchQueue.main.async {
            result(error == nil)
          }
        }

      default:
        result(FlutterMethodNotImplemented)
      }
    }

    // 2. Real Interactive Three.js 3D Chibi Doctor via WKWebView + local asset scheme handler
    let chibiFactory = EnergyUpChibi3dFactory(registrar: registrar)
    registrar.register(chibiFactory, withId: "energyup/chibi3d")
  }

  // Show notification banners even while the app is open in the foreground
  override func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .sound, .list])
    } else {
      completionHandler([.alert, .sound])
    }
  }
}

/// Serves bundled Flutter 3D assets over `energyup://local/...` so ES modules (Three.js)
/// load offline inside WKWebView with proper MIME types and zero file:// CORS errors.
private final class EnergyUpChibiSchemeHandler: NSObject, WKURLSchemeHandler {
  private let registrar: FlutterPluginRegistrar

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
  }

  func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
    guard let url = urlSchemeTask.request.url else {
      urlSchemeTask.didFailWithError(NSError(domain: "EnergyUpChibi3d", code: 400))
      return
    }
    var relPath = url.path
    while relPath.hasPrefix("/") {
      relPath.removeFirst()
    }
    if relPath.isEmpty {
      relPath = "chibi_3d.html"
    }

    let assetPath = "assets/chibi3d/\(relPath)"
    let key = registrar.lookupKey(forAsset: assetPath)
    guard let filePath = Bundle.main.path(forResource: key, ofType: nil),
          let data = try? Data(contentsOf: URL(fileURLWithPath: filePath)) else {
      let err = NSError(
        domain: "EnergyUpChibi3d",
        code: 404,
        userInfo: [NSLocalizedDescriptionKey: "Asset not found: \(assetPath)"]
      )
      urlSchemeTask.didFailWithError(err)
      return
    }

    let mimeType: String
    if relPath.hasSuffix(".html") {
      mimeType = "text/html"
    } else if relPath.hasSuffix(".js") || relPath.hasSuffix(".mjs") {
      mimeType = "application/javascript"
    } else if relPath.hasSuffix(".css") {
      mimeType = "text/css"
    } else if relPath.hasSuffix(".png") {
      mimeType = "image/png"
    } else if relPath.hasSuffix(".json") {
      mimeType = "application/json"
    } else {
      mimeType = "application/octet-stream"
    }

    let response = URLResponse(
      url: url,
      mimeType: mimeType,
      expectedContentLength: data.count,
      textEncodingName: mimeType.hasPrefix("text/") || mimeType == "application/javascript" ? "utf-8" : nil
    )
    urlSchemeTask.didReceive(response)
    urlSchemeTask.didReceive(data)
    urlSchemeTask.didFinish()
  }

  func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {
    // Synchronous bundle reads complete immediately.
  }
}

private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
  private weak var target: WKScriptMessageHandler?
  init(target: WKScriptMessageHandler) {
    self.target = target
  }
  func userContentController(
    _ userContentController: WKUserContentController,
    didReceive message: WKScriptMessage
  ) {
    target?.userContentController(userContentController, didReceive: message)
  }
}

private final class EnergyUpChibi3dFactory: NSObject, FlutterPlatformViewFactory {
  private let registrar: FlutterPluginRegistrar

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    return EnergyUpChibi3dPlatformView(
      frame: frame,
      viewId: viewId,
      args: args as? [String: Any],
      registrar: registrar
    )
  }
}

private final class EnergyUpChibi3dPlatformView: NSObject, FlutterPlatformView, WKNavigationDelegate, WKScriptMessageHandler {
  private let webView: WKWebView
  private let channel: FlutterMethodChannel
  private var initialState: [String: Any]?
  private var isPageLoaded = false

  init(
    frame: CGRect,
    viewId: Int64,
    args: [String: Any]?,
    registrar: FlutterPluginRegistrar
  ) {
    let config = WKWebViewConfiguration()
    config.setURLSchemeHandler(EnergyUpChibiSchemeHandler(registrar: registrar), forURLScheme: "energyup")
    config.allowsInlineMediaPlayback = true
    if #available(iOS 10.0, *) {
      config.mediaTypesRequiringUserActionForPlayback = []
    }

    let contentController = WKUserContentController()
    config.userContentController = contentController

    let wv = WKWebView(frame: frame, configuration: config)
    wv.isOpaque = false
    wv.backgroundColor = .clear
    wv.scrollView.isScrollEnabled = false
    wv.scrollView.bounces = false
    wv.scrollView.backgroundColor = .clear
    self.webView = wv

    self.channel = FlutterMethodChannel(
      name: "energyup/chibi3d_\(viewId)",
      binaryMessenger: registrar.messenger()
    )
    self.initialState = args

    super.init()

    contentController.add(WeakScriptMessageHandler(target: self), name: "chibiEmote")
    wv.navigationDelegate = self
    if let interactive = args?["interactive"] as? Bool {
      wv.isUserInteractionEnabled = interactive
    }

    channel.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(nil)
        return
      }
      switch call.method {
      case "syncState":
        if let dict = call.arguments as? [String: Any] {
          self.initialState = dict
          self.postJsMessage(dict)
        }
        result(nil)
      case "sendEmote":
        if let dict = call.arguments as? [String: Any] {
          self.postJsMessage(dict)
        }
        result(nil)
      case "setInteractive":
        if let enabled = call.arguments as? Bool {
          self.webView.isUserInteractionEnabled = enabled
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    if let url = URL(string: "energyup://local/chibi_3d.html?v=7") {
      wv.load(URLRequest(url: url))
    }
  }

  deinit {
    webView.configuration.userContentController.removeScriptMessageHandler(forName: "chibiEmote")
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView {
    return webView
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    isPageLoaded = true
    if let st = initialState {
      var payload = st
      payload["type"] = "state"
      postJsMessage(payload)
    }
  }

  private func postJsMessage(_ payload: [String: Any]) {
    guard isPageLoaded,
          let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
          let json = String(data: data, encoding: .utf8) else {
      return
    }
    let js = "window.dispatchEvent(new MessageEvent('message', { data: \(json) }));"
    webView.evaluateJavaScript(js, completionHandler: nil)
  }

  func userContentController(
    _ userContentController: WKUserContentController,
    didReceive message: WKScriptMessage
  ) {
    if let body = message.body as? [String: Any] {
      channel.invokeMethod("onMessage", arguments: body)
    }
  }
}
