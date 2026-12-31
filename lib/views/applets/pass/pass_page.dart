import 'package:canokey_console/controller/applets/pass/pass_controller.dart';
import 'package:canokey_console/generated/l10n.dart';
import 'package:canokey_console/helper/utils/app_platform.dart';
import 'package:canokey_console/helper/widgets/applet_disabled_screen.dart';
import 'package:canokey_console/helper/widgets/poll_canokey_screen.dart';
import 'package:canokey_console/helper/widgets/responsive_grid.dart';
import 'package:canokey_console/views/applets/pass/widgets/slot_card.dart';
import 'package:canokey_console/views/layout/layout.dart';
import 'package:canokey_console/views/layout/top_bar.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

class PassPage extends StatefulWidget {
  const PassPage({super.key});

  @override
  State<PassPage> createState() => _PassPageState();
}

class _PassPageState extends State<PassPage> {
  final _controller = Get.put(PassController());

  @override
  Widget build(BuildContext context) =>
      GetBuilder(init: _controller, builder: (_) => _buildLayout(context));

  Widget _buildLayout(BuildContext context) {
    final available = _controller.polled && _controller.disabledMessage == null;
    return Layout(
      pageWidth: available ? PageWidth.standard : PageWidth.status,
      title: 'Pass',
      onRefresh: _controller.refreshData,
      topActions: available && (isWeb() || isIOSApp())
          ? TopBarRefreshButton(onPressed: _controller.refreshData)
          : const SizedBox.shrink(),
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_controller.disabledMessage != null) {
      return AppletDisabledScreen(
        message: _controller.disabledMessage!,
        onRead: _controller.refreshData,
      );
    }
    if (!_controller.polled) {
      return PollCanoKeyScreen(
        previouslyRead: _controller.sourceSerial != null,
        onRead: _controller.refreshData,
      );
    }

    final slots = [
      SlotCard(
        title: S.of(context).passSlotShort,
        slot: _controller.slotShort,
        slotIndex: PassController.short,
        controller: _controller,
      ),
      SlotCard(
        title: S.of(context).passSlotLong,
        slot: _controller.slotLong,
        slotIndex: PassController.long,
        controller: _controller,
      ),
    ];
    return ResponsiveGrid(
      maxColumns: MediaQuery.textScalerOf(context).scale(14) <= 18 ? 2 : 1,
      minWidth: 326,
      spacing: 20,
      equalRowHeight: false,
      children: slots,
    );
  }
}
