import 'package:canokey_console/views/applets/piv/widgets/piv_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final scale in [1.0, 1.8]) {
    testWidgets(
      'button targets fit for short, long and disabled labels at scale $scale',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: Row(
                  children: [
                    PivButton(label: 'Cancel', onPressed: () {}),
                    PivButton(
                      label: 'Create Certificate',
                      onPressed: () {},
                      primary: true,
                    ),
                    const PivButton(
                      label: 'Download Attestation',
                      onPressed: null,
                      icon: Icons.download,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        final buttons = find.byType(PivButton);
        Rect? previous;
        for (var i = 0; i < 3; i++) {
          final bounds = tester.getRect(buttons.at(i));
          expect(bounds.width, 120);
          expect(bounds.height, greaterThanOrEqualTo(48));
          if (previous != null) expect(bounds.overlaps(previous), isFalse);
          final text = find.descendant(
            of: buttons.at(i),
            matching: find.byType(Text),
          );
          final label = tester.widget<Text>(text);
          expect(label.maxLines, isNull);
          expect(label.overflow, isNot(TextOverflow.ellipsis));
          expect(
            bounds.contains(tester.getBottomRight(text) - const Offset(.1, .1)),
            isTrue,
          );
          previous = bounds;
        }
        expect(tester.takeException(), isNull);
      },
    );
  }
}
