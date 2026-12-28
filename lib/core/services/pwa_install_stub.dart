import 'package:flutter/foundation.dart';

Future<bool> promptPwaInstallImpl() async => false;

bool canPromptPwaInstallImpl() => false;

bool isPwaInstalledImpl() => false;

void removeWebSplashImpl() {}

VoidCallback listenPwaEventsImpl({
  VoidCallback? onPromptReady,
  VoidCallback? onInstalled,
}) {
  return () {};
}
