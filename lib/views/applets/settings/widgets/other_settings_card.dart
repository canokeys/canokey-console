import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/storage/local_storage.dart';
import 'package:canokey_console/helper/theme/app_notifier.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/utils/build_info.dart';
import 'package:canokey_console/helper/utils/icp_filing.dart';
import 'package:canokey_console/helper/utils/logging.dart';
import 'package:canokey_console/helper/widgets/applet_section_card.dart';
import 'package:canokey_console/helper/widgets/spacing.dart';
import 'package:canokey_console/views/applets/settings/dialogs/clear_pin_cache_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/language_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/nfc_sound_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/start_page_dialog.dart';
import 'package:canokey_console/views/applets/settings/dialogs/theme_mode_dialog.dart';
import 'package:canokey_console/views/applets/settings/widgets/info_item.dart';
import 'package:canokey_console/views/applets/settings/widgets/settings_surface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class OtherSettingsCard extends StatefulWidget {
  final bool showNfcSound;

  const OtherSettingsCard({super.key, required this.showNfcSound});

  @override
  State<OtherSettingsCard> createState() => _OtherSettingsCardState();
}

class _OtherSettingsCardState extends State<OtherSettingsCard> {
  PackageInfo _packageInfo = PackageInfo(
    appName: 'Unknown',
    packageName: 'Unknown',
    version: 'Unknown',
    buildNumber: 'Unknown',
    buildSignature: 'Unknown',
    installerStore: 'Unknown',
  );

  late final TapGestureRecognizer _repoRecognizer;
  late final TapGestureRecognizer _privacyPolicyRecognizer;
  late final TapGestureRecognizer _feedbackEmailRecognizer;
  late final TapGestureRecognizer _icpFilingRecognizer;
  late final TapGestureRecognizer _commitRecognizer;

  @override
  void initState() {
    super.initState();
    _repoRecognizer = TapGestureRecognizer()
      ..onTap = () =>
          _launchUrl(Uri.parse('https://github.com/canokeys/canokey-console'));
    _privacyPolicyRecognizer = TapGestureRecognizer()
      ..onTap = () => _launchUrl(Uri.parse(_privacyPolicyUrl));
    _feedbackEmailRecognizer = TapGestureRecognizer()
      ..onTap = () => _launchUrl(Uri(scheme: 'mailto', path: _feedbackEmail));
    _icpFilingRecognizer = TapGestureRecognizer()
      ..onTap = () => _launchUrl(Uri.parse(icpFilingUrl));
    _commitRecognizer = TapGestureRecognizer()
      ..onTap = () => _launchUrl(Uri.parse(BuildInfo.commitUrl));
    _initPackageInfo();
  }

  @override
  void dispose() {
    _repoRecognizer.dispose();
    _commitRecognizer.dispose();
    _privacyPolicyRecognizer.dispose();
    _feedbackEmailRecognizer.dispose();
    _icpFilingRecognizer.dispose();
    super.dispose();
  }

  bool get _isChinese => Localizations.localeOf(context).languageCode == 'zh';

  String get _privacyPolicyUrl => _isChinese
      ? 'https://www.canokeys.com/privacy/'
      : 'https://www.canokeys.org/privacy/';

  String get _feedbackEmail =>
      _isChinese ? 'support@canokeys.com' : 'support@canokeys.org';

  Future<void> _initPackageInfo() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    setState(() {
      _packageInfo = info;
    });
  }

  Future<void> _launchUrl(Uri url) async {
    Logging.logger('Settings:Page')
        .t('Call _OtherSettingsCardState._launchUrl');
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final languageName = ThemeCustomizer.instance.currentLanguage.languageName;
    final themeMode =
        context.watch<AppNotifier?>()?.themeMode ??
        ThemeCustomizer.instance.theme;
    final startPage = StartPageDialog.pageName(
      context,
      LocalStorage.getStartPage() ?? '/',
    );
    final icpFiling = icpFilingNumber();
    return AppletSectionCard(
      title: S.of(context).settingsOtherSettings,
      child: SettingsRows(
        children: [
          InfoItem(
            title: S.of(context).settingsLanguage,
            value: languageName,
            onTap: LanguageDialog.show,
          ),
          InfoItem(
            title: S.of(context).settingsAppearance,
            value: ThemeModeDialog.modeLabel(context, themeMode),
            onTap: ThemeModeDialog.show,
          ),
          InfoItem(
            title: S.of(context).settingsStartPage,
            value: startPage,
            onTap: () async {
              await StartPageDialog.show();
              if (mounted) setState(() {});
            },
          ),
          InfoItem(
            title: S.of(context).settingsClearPinCache,
            value: '',
            onTap: () => ClearPinCacheDialog.show(),
          ),
          if (widget.showNfcSound) ...{
            InfoItem(
              title: S.of(context).nfcSound,
              value: '',
              onTap: () => NfcSoundDialog.show(),
            ),
          },
          InfoItem(
            title: S.of(context).logsTitle,
            value: '',
            onTap: () => Get.toNamed('/logs'),
          ),
          InfoItem(
            title: S.of(context).about,
            value: '',
            onTap: () => showAboutDialog(
              context: context,
              barrierDismissible: false,
              applicationName: S.of(context).homeScreenTitle,
              applicationVersion:
                  '${_packageInfo.version} / build ${_packageInfo.buildNumber}'
                      .trim(),
              applicationIcon: Image.asset(
                'assets/images/logo/logo_icon_dark.png',
                width: 75,
                height: 75,
              ),
              applicationLegalese: '© 2026 canokeys.org',
              children: [
                if (BuildInfo.commit.isNotEmpty) ...[
                  Padding(
                    padding: Spacing.y(8),
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(text: '${S.of(context).buildCommit}  '),
                          TextSpan(
                            text: BuildInfo.shortCommit,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              decoration: TextDecoration.underline,
                            ),
                            recognizer: _commitRecognizer,
                          ),
                        ],
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                ],
                if (BuildInfo.localTime.isNotEmpty)
                  Padding(
                    padding: Spacing.y(8),
                    child: Text(
                      '${S.of(context).buildTime}  ${BuildInfo.localTime}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                Padding(
                  padding: Spacing.y(8),
                  child: Text(
                    S.of(context).appDescription,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(text: S.of(context).beforeSourceLink),
                      TextSpan(
                        text: 'canokeys/canokey-console',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _repoRecognizer,
                      ),
                    ],
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (isIOSApp() || isAndroidApp()) ...[
                  Spacing.height(12),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: S.of(context).privacyPolicy,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            decoration: TextDecoration.underline,
                          ),
                          recognizer: _privacyPolicyRecognizer,
                        ),
                      ],
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
                Spacing.height(12),
                RichText(
                  text: TextSpan(
                    children: [
                      TextSpan(text: '${S.of(context).feedback}: '),
                      TextSpan(
                        text: _feedbackEmail,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          decoration: TextDecoration.underline,
                        ),
                        recognizer: _feedbackEmailRecognizer,
                      ),
                    ],
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ),
                if (widget.showNfcSound) ...[
                  Spacing.height(12),
                  Text(
                    S.of(context).soundCredit,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                if (icpFiling != null) ...[
                  Spacing.height(12),
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: icpFiling,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.primary,
                            decoration: TextDecoration.underline,
                          ),
                          recognizer: _icpFilingRecognizer,
                        ),
                      ],
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
