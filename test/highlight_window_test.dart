import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/dart.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';

/// daylight (P2): windowed highlighting.
void main() {
  const keyword = Color(0xffc678dd); // atom-one-dark 'keyword'
  const comment = Color(0xff5c6370);

  Future<CodeIndicatorValueNotifier> pump(WidgetTester tester, CodeLineEditingController ctl, CodeScrollController scroll,
      {int? windowAbove}) async {
    late CodeIndicatorValueNotifier indicator;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 800,
          height: 400,
          child: CodeEditor(
            controller: ctl,
            scrollController: scroll,
            wordWrap: false,
            style: CodeEditorStyle(
              fontSize: 14,
              codeTheme: CodeHighlightTheme(
                languages: {'dart': CodeHighlightThemeMode(mode: langDart)},
                theme: atomOneDarkTheme,
                windowAbove: windowAbove,
                windowLines: 200,
              ),
            ),
            indicatorBuilder: (context, editing, chunks, notifier) {
              indicator = notifier;
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    ));
    return indicator;
  }

  /// The colour drawn at [offset] of the first visible line whose index is [line].
  Color? colorAt(CodeIndicatorValueNotifier indicator, int line, int offset) {
    for (final p in indicator.value?.paragraphs ?? const <CodeLineRenderParagraph>[]) {
      if (p.index != line) continue;
      final span = p.paragraph.getSpanForPosition(TextPosition(offset: offset));
      return span?.style?.color;
    }
    return null;
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
    }
  }

  testWidgets('a long document is highlighted around the visible lines, also after scrolling far down', (tester) async {
    final text = List.generate(30000, (i) => 'final x$i = $i;').join('\n');
    final ctl = CodeLineEditingController.fromText(text);
    final scroll = CodeScrollController();
    final indicator = await pump(tester, ctl, scroll, windowAbove: 1000);
    await settle(tester);
    expect(colorAt(indicator, 0, 1), keyword, reason: 'the top is highlighted');

    final firstVisible = indicator.value!.paragraphs.first;
    scroll.verticalScroller.jumpTo(firstVisible.preferredLineHeight * 20000);
    await settle(tester);
    final line = indicator.value!.paragraphs.first.index;
    expect(line, greaterThan(19000));
    expect(colorAt(indicator, line, 1), keyword, reason: 'the window moved to the visible lines');

    // An edit re-highlights the window (not the document).
    ctl.selection = CodeLineSelection.collapsed(index: line, offset: 0);
    ctl.replaceSelection('// ');
    await settle(tester);
    expect(colorAt(indicator, line, 1), comment);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    ctl.dispose();
    scroll.dispose();
  });

  testWidgets('a comment opened shortly above the window is still a comment', (tester) async {
    final lines = List.generate(5000, (i) => 'final x$i = $i;');
    lines[2850] = '/*';
    lines[3100] = '*/';
    final ctl = CodeLineEditingController.fromText(lines.join('\n'));
    final scroll = CodeScrollController();
    final indicator = await pump(tester, ctl, scroll, windowAbove: 1000);
    await settle(tester);
    final height = indicator.value!.paragraphs.first.preferredLineHeight;
    scroll.verticalScroller.jumpTo(height * 3000);
    await settle(tester);
    final line = indicator.value!.paragraphs.first.index;
    expect(line, inInclusiveRange(2990, 3010));
    expect(colorAt(indicator, line, 1), comment, reason: 'the window starts 200 lines up, inside the comment');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    ctl.dispose();
    scroll.dispose();
  });

  testWidgets('without windowAbove the whole document is highlighted as before', (tester) async {
    final ctl = CodeLineEditingController.fromText(List.generate(3000, (i) => 'final x$i = $i;').join('\n'));
    final scroll = CodeScrollController();
    final indicator = await pump(tester, ctl, scroll);
    await settle(tester);
    expect(colorAt(indicator, 0, 1), keyword);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    ctl.dispose();
    scroll.dispose();
  });
}
