import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:canokey_console/helper/widgets/app_dialog.dart';
import 'package:flutter/material.dart';

class ThemeModeDialog extends StatefulWidget {
  const ThemeModeDialog({super.key});

  static Future<void> show() => AppDialog.show(const ThemeModeDialog());

  static String modeLabel(BuildContext context, ThemeMode mode) {
    final s = S.of(context);
    return switch (mode) {
      ThemeMode.system => s.settingsThemeSystem,
      ThemeMode.light => s.settingsThemeLight,
      ThemeMode.dark => s.settingsThemeDark,
    };
  }

  @override
  State<ThemeModeDialog> createState() => _ThemeModeDialogState();
}

class _ThemeModeDialogState extends State<ThemeModeDialog> {
  ThemeMode _mode = ThemeCustomizer.instance.theme;

  Future<void> _save() async {
    if (!await LocalStorage.setThemeMode(_mode)) {
      throw StateError('Could not save appearance preference');
    }
    ThemeCustomizer.setTheme(_mode);
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AppDialogSurface(
      child: SizedBox(
        width: AppDialogWidth.compact,
        child: AppDialogLayout(
          header: AppDialogHeader(
            title: s.settingsAppearance,
            icon: Icons.brightness_6_outlined,
          ),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final mode in ThemeMode.values)
                AppDialogChoice(
                  title: ThemeModeDialog.modeLabel(context, mode),
                  selected: _mode == mode,
                  onTap: () => setState(() => _mode = mode),
                ),
            ],
          ),
          actions: [
            AppDialogAction(
              label: s.cancel,
              secondary: true,
              onPressed: () => Navigator.of(context).pop(),
            ),
            AppDialogAction(label: s.save, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
