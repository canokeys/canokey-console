import 'package:canokey_console/controller/base/layout_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/theme/console_style.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/views/layout/left_bar.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

enum ConsoleWidth {
  phone(16),
  tablet(24),
  desktop(40);

  const ConsoleWidth(this.gutter);
  final double gutter;
  static ConsoleWidth of(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return width < 768
        ? phone
        : width < 1024
        ? tablet
        : desktop;
  }
}

enum PageWidth {
  status(520),
  form(760),
  standard(860),
  home(1240),
  credentials(820),
  settings(1180),
  professional(1580),
  workspace(1360),
  full(double.infinity);

  const PageWidth(this.limit);
  final double limit;
}

class Layout extends StatelessWidget {
  final PageWidth pageWidth;
  static bool notSupported = false;
  final Widget? child, footer, topActions;
  final Future<bool> Function()? beforeLeave;
  final String title;
  final bool compactHeader;
  final Future<void> Function()? onRefresh;
  final bool scrollable;
  final LayoutController? controller;
  const Layout({
    super.key,
    this.child,
    this.compactHeader = false,
    this.pageWidth = PageWidth.standard,
    this.topActions,
    this.footer,
    this.beforeLeave,
    this.onRefresh,
    this.title = '',
    this.scrollable = true,
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    final page = GetBuilder<LayoutController>(
      // Both routes can be mounted during a transition. Scaffold and scroll
      // keys belong to this layout, including when another page is pushed.
      global: false,
      autoRemove: false,
      dispose: (state) => state.controller?.onDelete(),
      init: controller ?? LayoutController(),
      builder: (layout) {
        final theme = Theme.of(context);
        if (notSupported) {
          return Scaffold(
            key: layout.scaffoldKey,
            appBar: AppBar(title: const Text('CanoKey Console')),
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Text(S.of(context).browserNotSupported),
            ),
          );
        }
        final width = ConsoleWidth.of(context);
        final drawer = width == ConsoleWidth.phone;
        final tablet = width == ConsoleWidth.tablet;
        final prefs = ThemeCustomizer.instance;
        final condensed = tablet
            ? !prefs.tabletExpanded
            : prefs.leftBarCondensed;
        final padding = EdgeInsets.symmetric(horizontal: width.gutter);
        Widget bounded(Widget widget) => Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: SizedBox(width: pageWidth.limit, child: widget),
        );
        final body = Padding(
          padding: padding,
          child: bounded(child ?? const SizedBox.shrink()),
        );
        final refresh = isIOSApp() && onRefresh != null;
        final viewport = !scrollable
            ? body
            : drawer || refresh
            ? CustomScrollView(
                key: layout.scrollKey,
                physics: refresh
                    ? const BouncingScrollPhysics(
                        parent: AlwaysScrollableScrollPhysics(),
                      )
                    : null,
                slivers: [
                  if (refresh)
                    CupertinoSliverRefreshControl(onRefresh: onRefresh!),
                  SliverToBoxAdapter(child: body),
                  const SliverToBoxAdapter(child: SizedBox(height: 24)),
                ],
              )
            : SingleChildScrollView(
                key: layout.scrollKey,
                padding: const EdgeInsets.only(bottom: 24),
                child: body,
              );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: theme.brightness == Brightness.dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: Scaffold(
            key: layout.scaffoldKey,
            resizeToAvoidBottomInset: !scrollable,
            drawer: drawer
                ? Drawer(
                    width: 232,
                    child: SafeArea(child: LeftBar(beforeLeave: beforeLeave)),
                  )
                : null,
            body: ColoredBox(
              color: theme.colorScheme.canvas,
              child: SafeArea(
                child: Row(
                  children: [
                    if (!drawer)
                      LeftBar(
                        beforeLeave: beforeLeave,
                        isCondensed: condensed,
                        onToggle: () => ThemeCustomizer.toggleLeftBarCondensed(
                          tablet: tablet,
                        ),
                      ),
                    Expanded(
                      child: Material(
                        color: theme.colorScheme.canvas,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: drawer ? EdgeInsets.zero : padding,
                              child: bounded(
                                TopBar(
                                  compact: compactHeader,
                                  title: title,
                                  actions: topActions,
                                  drawer: drawer,
                                ),
                              ),
                            ),
                            Expanded(child: viewport),
                            if (footer != null)
                              Padding(
                                padding: padding,
                                child: bounded(footer!),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    return scrollable ? _KeyboardStablePage(child: page) : page;
  }
}

class _KeyboardStablePage extends StatelessWidget {
  final Widget child;

  const _KeyboardStablePage({required this.child});

  @override
  Widget build(BuildContext context) {
    final mediaQuery = MediaQuery.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: mediaQuery.viewInsets.bottom),
      child: MediaQuery(
        data: mediaQuery.copyWith(
          padding: mediaQuery.viewPadding,
          viewInsets: EdgeInsets.zero,
        ),
        child: child,
      ),
    );
  }
}
