import 'dart:collection';

import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:hyper_webview_flutter/hyper_webview_flutter.dart';

class InAppWebviewPaymentPage extends StatefulWidget {
  final String url;

  const InAppWebviewPaymentPage({super.key, required this.url});

  @override
  State<InAppWebviewPaymentPage> createState() =>
      _InAppWebviewPaymentPageState();
}

class _InAppWebviewPaymentPageState extends State<InAppWebviewPaymentPage> {
  final HyperWebviewFlutter _hyperWebviewFlutterPlugin = HyperWebviewFlutter();

  @override
  Widget build(BuildContext context) {
    return InAppWebView(
      initialUrlRequest: URLRequest(url: WebUri(widget.url)),
      initialSettings: InAppWebViewSettings(isInspectable: true),
      initialUserScripts: UnmodifiableListView([
        UserScript(
          source: HyperWebviewFlutter.inAppWebViewBridgeScript,
          injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
          forMainFrameOnly: false,
        ),
      ]),
      onWebViewCreated: (controller) {
        _hyperWebviewFlutterPlugin.attachGeneric(
          evaluateJavascript: (js) => controller.evaluateJavascript(source: js),
        );
        controller.addJavaScriptHandler(
          handlerName: HyperWebviewFlutter.bridgeName,
          callback: (args) {
            _hyperWebviewFlutterPlugin.handleBridgeMessage(args.first);
          },
        );
      },
    );
  }
}
