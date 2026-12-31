import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Browser tests and the USB/IP harness run without a bundled font manifest.
  if (kIsWeb || const bool.fromEnvironment('CANOKEY_USBIP')) {
    await testMain();
    return;
  }
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  // Load the bundled weights before a widget tree exists. Late font-change
  // notifications otherwise schedule layout during Flutter test teardown.
  setUpAll(() async {
    await GoogleFonts.pendingFonts([
      for (final weight in [
        FontWeight.w300,
        FontWeight.w400,
        FontWeight.w500,
        FontWeight.w600,
        FontWeight.w700,
      ]) ...[
        GoogleFonts.ibmPlexSans(fontWeight: weight),
        GoogleFonts.poppins(fontWeight: weight),
      ],
      GoogleFonts.raleway(fontWeight: FontWeight.w800),
      GoogleFonts.aBeeZee(),
      GoogleFonts.abel(),
    ]);
  });
  await testMain();
}
