import 'package:liquid_flutter/liquid_flutter.dart';

/// Whether [platform] uses Apple keyboard conventions (Command/Option).
bool isAppleMarkdownPlatform(LdPlatform platform) => switch (platform) {
  LdPlatform.macos ||
  LdPlatform.ios ||
  LdPlatform.webMacOS ||
  LdPlatform.webIOS => true,
  _ => false,
};
