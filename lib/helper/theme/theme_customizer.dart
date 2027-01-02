import 'package:canokey_console/helper/localization/language.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:flutter/material.dart';

class ThemeCustomizer {
  ThemeCustomizer();

  static final _listeners = <VoidCallback>[];

  Language currentLanguage = Language.languages.first;

  ThemeMode theme = ThemeMode.system;

  Brightness get brightness => switch (theme) {
    ThemeMode.light => Brightness.light,
    ThemeMode.dark => Brightness.dark,
    ThemeMode.system =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness,
  };

  bool leftBarCondensed = false;
  bool tabletExpanded = false;

  static ThemeCustomizer instance = ThemeCustomizer();

  static void addListener(VoidCallback callback) {
    _listeners.add(callback);
  }

  static void removeListener(VoidCallback callback) {
    _listeners.remove(callback);
  }

  static void _notify() {
    for (final listener in List.of(_listeners)) {
      listener();
    }
  }

  static void setTheme(ThemeMode theme) {
    Logging.logger('Theme').t('Call ThemeCustomizer.setTheme');
    if (theme == instance.theme) return;
    instance.theme = theme;
    _notify();
  }

  static void systemBrightnessChanged() {
    if (instance.theme == ThemeMode.system) _notify();
  }

  static void toggleLeftBarCondensed({bool tablet = false}) {
    Logging.logger('Theme').t('Call ThemeCustomizer.toggleLeftBarCondensed');
    if (tablet) {
      instance.tabletExpanded = !instance.tabletExpanded;
    } else {
      instance.leftBarCondensed = !instance.leftBarCondensed;
    }
    _notify();
  }

  @override
  String toString() {
    return 'ThemeCustomizer{theme: $theme}';
  }
}
