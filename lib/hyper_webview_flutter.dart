/*
 * Copyright (c) Juspay Technologies.
 *
 * This source code is licensed under the AGPL 3.0 license found in the
 * LICENSE file in the root directory of this source tree.
 */
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'dart:developer';
import 'dart:convert';
import 'dart:io' show Platform;

class HyperWebviewFlutter {
  late Future<void> Function(String) _runJavaScript;
  // Bridge Name for Android
  static const HYPER_SDK_BRIDGE = 'HyperWebViewBridge';
  // Bridge Name for IOS platform
  static const HYPER_SDK_BRIDGE_IOS = 'HyperWebViewBridgeIOS';
  static MethodChannel nativeChannel = const MethodChannel("NativeChannel");
  static MethodChannel dartChannel = const MethodChannel("DartChannel");

  // Allowed functions from JS
  List<String> allowedMethods = const [
    'findApps',
    'openApp',
    'getResourceByName',
    'canOpenApp'
  ];

  /// Constructor for plugin class. It creates a channel to send result to webview controller.
  HyperWebviewFlutter() {
    dartChannel.setMethodCallHandler((call) {
      try {
        switch (call.method) {
          case 'onActivityResult':
            Map<String, dynamic> args =
                Map<String, dynamic>.from(call.arguments);
            int requestCode = args['requestCode'] ?? -1;
            int resultCode = args['resultCode'] ?? -1;
            dynamic payload = args['payload'];
            bool isEncoded = args["is_encoded"] ?? false;
            _returnResultInWebview(requestCode, resultCode, payload, isEncoded);
            break;
          case 'didBecomeActive':
            _fireOnEvent();
            break;
          default:
            throw 'Not handled for function ${call.method}';
        }
      } catch (e) {
        log("HyperWebviewFlutter(DartChannel) Error: $e");
      }
      return Future.value(null);
    });
  }

  /// @nodoc
  String _sanitizedResultData(dynamic data, bool isEncoded) {
    data = data ?? {};

    if (isEncoded && data is String) {
      Codec<dynamic, String> codec = utf8.fuse(base64);
      data = codec.decode(data);
    }

    // Check if data is a valid JSON string and needs to be encoded
    if (data is String) {
      try {
        // If valid JSON, return as is, no need to jsonEncode again
        jsonDecode(data);
        return data;
      } catch (e) {
        // If not valid JSON, proceed to encode
      }
    }

    return jsonEncode(data);
  }

  /// Function to send result to all iFrames.
  void _returnResultInWebview(
      int requestCode, int resultCode, dynamic result, bool isEncoded) {
    String sanitizedData = _sanitizedResultData(result, isEncoded);
    String payload = """
      JSON.stringify({
        name: 'onActivityResult',
        payload: JSON.stringify({
          requestCode: '$requestCode',
          resultCode: '$resultCode',
          data: '$sanitizedData'
        })
      })
    """;
    String cmd = """
      try{
        const message = $payload;
        window.postMessage(message,"*");
        const iFrames = document.querySelectorAll('iframe');
        iFrames.forEach(function(iFrame) {
          iFrame.contentWindow.postMessage(message, '*');
        });
      }catch(e){ }
    """;
    _runJavaScript(cmd);
  }

  /// To send didBecomeActive event to iFrames when user comes back to app after completing txn via UPI App.
  void _fireOnEvent() {
    String payload = """
      JSON.stringify({
        name: "didBecomeActive",
        payload: "{}"
      })
    """;
    String cmd = """
      try{
        const message = $payload;
        window.postMessage(message,"*");
        const iFrames = document.querySelectorAll('iframe');
        iFrames.forEach(function(iFrame) {
          iFrame.contentWindow.postMessage(message, '*');
        });
      }catch(e){ }
    """;
    _runJavaScript(cmd);
  }

  /// Name of this platform's JavaScript bridge. With flutter_inappwebview,
  /// register your JavaScript handler under this name.
  static String get bridgeName =>
      Platform.isAndroid ? HYPER_SDK_BRIDGE : HYPER_SDK_BRIDGE_IOS;

  /// Defines only the current platform's bridge: the payment page uses the iOS
  /// argument format whenever HyperWebViewBridgeIOS exists, even on Android.
  static String get inAppWebViewBridgeScript {
    final name = bridgeName;
    return """
      (function () {
        if (window['$name']) return;
        var queue = [];
        function bridge() {
          var b = window.flutter_inappwebview;
          return b && typeof b.callHandler === 'function' ? b : null;
        }
        function flush() {
          var b = bridge();
          if (!b) return;
          while (queue.length) b.callHandler('$name', queue.shift());
        }
        window.addEventListener('flutterInAppWebViewPlatformReady', flush);
        window['$name'] = {
          postMessage: function (message) {
            var b = bridge();
            if (b) {
              flush();
              b.callHandler('$name', message);
            } else {
              queue.push(message);
            }
          }
        };
      })();
    """;
  }

  /// Adds javascript channel to communicate Attaches the Bridge Interfaces.
  /// {@category Required}
  void attach(WebViewController c) {
    c.setJavaScriptMode(JavaScriptMode.unrestricted);
    _runJavaScript = c.runJavaScript;
    c.addJavaScriptChannel(bridgeName,
        onMessageReceived: (message) => handleBridgeMessage(message.message));
  }

  /// For WebViews other than webview_flutter, e.g. flutter_inappwebview. See README.
  void attachGeneric(
      {required Future<void> Function(String) evaluateJavascript}) {
    _runJavaScript = evaluateJavascript;
  }

  /// Handles a bridge message. With [attachGeneric], call it from your
  /// JavaScript handler registered under [bridgeName].
  void handleBridgeMessage(String message) {
    var data = jsonDecode(message);
    var fnName = data['fnName'] as String;
    onErrorCallback() => _returnResultInWebview(-1, -1, null, false);
    if (allowedMethods.contains(fnName)) {
      var args = data['args'].cast<dynamic>();
      nativeChannel.invokeMethod(fnName, args).catchError((e) {
        log("HyperWebviewFlutter: attach() Error: $e");
        onErrorCallback();
      });
    } else {
      onErrorCallback();
    }
  }
}
