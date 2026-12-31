import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

class ClerkAuthService {
  ClerkAuthService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('pamodzi/clerk_auth');

  final MethodChannel _channel;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<String?> signIn() async {
    if (kIsWeb) {
      await launchUrl(Uri.parse('/sign-in'), mode: LaunchMode.platformDefault);
      return null;
    }
    if (!isSupported) return null;
    try {
      return (await _channel.invokeMethod<String>('signIn'))?.trim();
    } on MissingPluginException {
      return null;
    }
  }

  Future<String?> currentSessionToken() async {
    if (!isSupported) return null;
    try {
      return (await _channel.invokeMethod<String>('getSessionToken'))?.trim();
    } on MissingPluginException {
      return null;
    }
  }

  Future<void> signOut() async {
    if (kIsWeb) {
      await launchUrl(Uri.parse('/sign-out'), mode: LaunchMode.platformDefault);
      return;
    }
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('signOut');
    } on MissingPluginException {
      return;
    }
  }
}
