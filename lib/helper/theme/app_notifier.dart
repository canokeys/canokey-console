import 'package:canokey_console/helper/theme/admin_theme.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:flutter/material.dart';

class AppNotifier extends ChangeNotifier with WidgetsBindingObserver {
  AppNotifier() {
    AdminTheme.setTheme();
    ThemeCustomizer.addListener(notifyListeners);
    WidgetsBinding.instance.addObserver(this);
  }

  ThemeMode get themeMode => ThemeCustomizer.instance.theme;

  @override
  void didChangePlatformBrightness() {
    ThemeCustomizer.systemBrightnessChanged();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    ThemeCustomizer.removeListener(notifyListeners);
    super.dispose();
  }
}
