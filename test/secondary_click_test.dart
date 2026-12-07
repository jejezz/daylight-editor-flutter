import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

void main() {
  testWidgets('a secondary click keeps the selection it is on and moves the caret elsewhere', (tester) async {
    final controller = CodeLineEditingController.fromText(['x' * 200, 'y' * 200].join(String.fromCharCode(10)));
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: CodeEditor(controller: controller, wordWrap: false))));
    await tester.pump(const Duration(milliseconds: 300));
    final onFirstLine = tester.getTopLeft(find.byType(CodeEditor)) + const Offset(150, 12);

    const all = CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 1, extentOffset: 200);
    controller.selection = all;
    await tester.tapAt(onFirstLine, buttons: kSecondaryButton);
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.selection, all);

    controller.selection = const CodeLineSelection(baseIndex: 1, baseOffset: 0, extentIndex: 1, extentOffset: 3);
    await tester.tapAt(onFirstLine, buttons: kSecondaryButton);
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.selection.isCollapsed, isTrue);
    expect(controller.selection.extentIndex, 0);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
