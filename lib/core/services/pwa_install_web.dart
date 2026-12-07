import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/foundation.dart';

Future<bool> promptPwaInstallImpl() async {
  try {
    final fn = globalContext.getProperty('promptPWAInstall'.toJS);
    if (fn != null && fn.typeofEquals('function')) {
      final promise =
          (fn as JSFunction).callAsFunction(globalContext) as JSPromise;
      final res = await promise.toDart;
      return (res as JSBoolean?)?.toDart ?? false;
    }
  } catch (_) {}
  return false;
}

bool canPromptPwaInstallImpl() {
  try {
    final prompt = globalContext.getProperty('deferredPWAInstallPrompt'.toJS);
    return prompt != null && !prompt.isUndefinedOrNull;
  } catch (_) {
    return false;
  }
}

bool isPwaInstalledImpl() {
  try {
    final fn = globalContext.getProperty('isPWAInstalled'.toJS);
    if (fn != null && fn.typeofEquals('function')) {
      final res = (fn as JSFunction).callAsFunction(globalContext);
      return (res as JSBoolean?)?.toDart ?? false;
    }
  } catch (_) {}
  return false;
}

void removeWebSplashImpl() {
  try {
    final fn = globalContext.getProperty('removeSplashFromWeb'.toJS);
    if (fn != null && fn.typeofEquals('function')) {
      (fn as JSFunction).callAsFunction(globalContext);
    }
  } catch (_) {}
}

VoidCallback listenPwaEventsImpl({
  VoidCallback? onPromptReady,
  VoidCallback? onInstalled,
}) {
  JSFunction? promptHandler;
  JSFunction? installedHandler;

  try {
    if (onPromptReady != null) {
      promptHandler = ((JSAny? _) => onPromptReady()).toJS;
      globalContext.callMethod(
        'addEventListener'.toJS,
        'mivafid-pwa-prompt-ready'.toJS,
        promptHandler,
      );
    }
    if (onInstalled != null) {
      installedHandler = ((JSAny? _) => onInstalled()).toJS;
      globalContext.callMethod(
        'addEventListener'.toJS,
        'mivafid-pwa-installed'.toJS,
        installedHandler,
      );
    }
  } catch (_) {}

  return () {
    try {
      if (promptHandler != null) {
        globalContext.callMethod(
          'removeEventListener'.toJS,
          'mivafid-pwa-prompt-ready'.toJS,
          promptHandler,
        );
      }
      if (installedHandler != null) {
        globalContext.callMethod(
          'removeEventListener'.toJS,
          'mivafid-pwa-installed'.toJS,
          installedHandler,
        );
      }
    } catch (_) {}
  };
}
