import 'dart:math';

import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
    final c = theme.colorScheme;
    test('${c.brightness.name} text, controls and navigation stay legible', () {
      void check(Color fg, Color bg, [double minimum = 4.5]) {
        final a = fg.computeLuminance(), b = bg.computeLuminance();
        expect(
          (max(a, b) + .05) / (min(a, b) + .05),
          greaterThanOrEqualTo(minimum),
          reason: '$fg on $bg',
        );
      }

      for (final surface in [
        c.canvas,
        c.surface,
        theme.dialogTheme.backgroundColor!,
        c.surfaceContainer,
        c.hover,
        c.primaryContainer,
      ]) {
        for (final text in [
          c.onSurface,
          c.onSurfaceVariant,
          c.muted,
          c.link,
          c.primary,
          c.info,
          c.attention,
          c.key,
          c.error,
          c.touch,
          c.tag,
          c.certificate,
        ]) {
          check(text, surface);
        }
        for (final indicator in [
          c.outline,
          c.brand,
          theme.inputDecorationTheme.focusedBorder!.borderSide.color,
          theme.iconButtonTheme.style!.side!.resolve({
            WidgetState.focused,
          })!.color,
        ]) {
          check(indicator, surface, 3);
        }
      }
      for (final (foreground, background) in [
        (c.onSecondaryContainer, c.secondaryContainer),
        (c.onSecondaryContainer, c.secondaryHover),
        (c.certificate, c.certificateSoft),
        (c.onSurfaceVariant, c.certificateSoft),
        (c.onPrimary, c.primary),
        (c.onPrimary, c.actionHover),
        (c.onError, c.error),
        (c.onErrorContainer, c.errorContainer),
        (c.link, c.primaryContainer),
        (c.info, c.infoSoft),
        (c.attention, c.attentionSoft),
      ]) {
        check(foreground, background);
      }
    });
  }
}
