import 'package:get/get.dart';
import 'package:canokey_console/helper/theme/theme_customizer.dart';

abstract class Controller extends GetxController {
  @override
  void onInit() {
    super.onInit();
    ThemeCustomizer.addListener(update);
  }

  @override
  void onClose() {
    ThemeCustomizer.removeListener(update);
    super.onClose();
  }
}
