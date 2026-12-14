import 'package:flutter/services.dart';

/// The app's own native code on Android (MainActivity.kt).
const androidChannel = MethodChannel('com.zariya.app/platform');

/// Closes the app completely, so the fingerprint is required again next time it is opened.
/// (Plain system back only hides the app on Android 12+, leaving it unlocked.)
Future<void> closeApp() => androidChannel.invokeMethod('closeApp');
