import 'package:canokey_console/helper/theme/app_fonts.dart';
import 'package:canokey_console/helper/theme/app_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('prefers CJK-capable Linux fonts for Chinese text', () {
    final fallback =
        AppTheme.lightTheme.textTheme.bodyMedium!.fontFamilyFallback;

    expect(fallback!.first, bundledCjkFontFamily);
    expect(fallback, contains('Noto Sans CJK SC'));
    expect(fallback, contains('Droid Sans Fallback'));
    expect(
      fallback.indexOf('Noto Sans CJK SC'),
      lessThan(fallback.indexOf('sans-serif')),
    );
    expect(
      AppTheme.darkTheme.textTheme.bodyMedium!.fontFamilyFallback,
      cjkFontFallback,
    );
  });
}
