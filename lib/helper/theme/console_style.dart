import 'package:flutter/material.dart';

/// Non-Material roles shared by application navigation, status and feedback.
extension ConsoleColors on ColorScheme {
  bool get _dark => brightness == Brightness.dark;
  Color get canvas => surfaceContainerLowest;
  Color get hover => surfaceContainerHigh;
  Color get brand => _dark ? const Color(0xff55d6ac) : const Color(0xff007f65);
  Color get certificateSoft =>
      _dark ? const Color(0xff2b304c) : const Color(0xffeaedfd);
  Color get secondaryHover =>
      _dark ? const Color(0xff285242) : const Color(0xffd8ece3);
  Color get actionHover =>
      _dark ? const Color(0xff70dfba) : const Color(0xff00634f);
  Color get link => _dark ? brand : const Color(0xff00634f);
  Color get muted => _dark ? const Color(0xff9ba99f) : const Color(0xff606b65);
  Color get edge => _dark ? const Color(0xff3c463f) : const Color(0xffd9dfd9);
  Color get info => _dark ? const Color(0xff94bfff) : const Color(0xff285fae);
  Color get infoSoft =>
      _dark ? const Color(0xff203349) : const Color(0xffe8f0fc);
  Color get key => _dark ? const Color(0xffc5acff) : const Color(0xff6947b2);
  Color get attention =>
      _dark ? const Color(0xffffca77) : const Color(0xff8c5006);
  Color get attentionSoft =>
      _dark ? const Color(0xff41331e) : const Color(0xfffff1d8);
  Color get touch => _dark ? const Color(0xffffad7e) : const Color(0xffa14a13);
  Color get certificate =>
      _dark ? const Color(0xffadb9ff) : const Color(0xff505ab4);
  Color get tag => _dark ? const Color(0xff6ad5d4) : const Color(0xff007070);

  /// Local monochrome issuer assets need the issuer's own tint.
  (String, Color)? issuerMark(String issuer) {
    final mark = switch (issuer.trim().toLowerCase()) {
      'google' => ('google', const Color(0xff4285f4)),
      'github' => ('github', const Color(0xff24292f)),
      'microsoft' => ('microsoft', const Color(0xff707c82)),
      'discord' => ('discord', const Color(0xff5865f2)),
      'aws' ||
      'amazon web services' ||
      'amazonaws' => ('amazonaws', const Color(0xff232f3e)),
      _ => null,
    };

    if (mark == null) return null;
    if (_dark && const {'github', 'amazonaws', 'microsoft'}.contains(mark.$1)) {
      return (mark.$1, onSurface);
    }
    return mark;
  }

  Color appIcon(String route) => switch (route) {
    '/applets/webauthn' => info,
    '/applets/pass' => touch,
    '/applets/piv' => certificate,
    '/applets/openpgp' => key,
    '/applets/ndef' => tag,
    '/settings' => onSurfaceVariant,
    _ => brand,
  };
}

abstract final class ConsoleStyle {
  static TextStyle otp(TextTheme t) => t.bodyLarge!.copyWith(
    fontFamily: mono,
    fontSize: 24,
    height: 32 / 24,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  static const rowInset = EdgeInsets.symmetric(horizontal: 12, vertical: 10);
  static const section = 32.0;
  static const gutter = 48.0;
  static const control = BorderRadius.all(Radius.circular(9));
  static const card = BorderRadius.all(Radius.circular(14));
  static const dialog = BorderRadius.all(Radius.circular(16));
  static const inset = EdgeInsets.all(20);
  static const mono = 'CanoKey Mono';
  static const feedback = Duration(milliseconds: 140);
  static Duration motion(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}
