import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

/// The original per-match position search (re_editor 0.10.0 `_findPosition`), kept here as the reference.
CodeLinePosition referencePosition(List<String> lines, int index) {
  int start = 0;
  int line = 0;
  int offset = -1;
  for (; line < lines.length; line++) {
    if (index <= start + lines[line].length) {
      offset = index - start;
      break;
    }
    start += lines[line].length + 1;
  }
  return CodeLinePosition(index: line, offset: offset);
}

List<CodeLineSelection> referenceMatches(String text, RegExp regExp) {
  final lines = text.split('\n');
  return [
    for (final m in regExp.allMatches(text))
      () {
        final s = referencePosition(lines, m.start);
        final e = referencePosition(lines, m.end);
        return CodeLineSelection(baseIndex: s.index, baseOffset: s.offset, extentIndex: e.index, extentOffset: e.offset);
      }(),
  ];
}

Future<List<CodeLineSelection>> findAll(String text, String pattern, {bool regex = false}) async {
  final ctl = CodeLineEditingController.fromText(text);
  final find = CodeFindController(ctl);
  find.findMode();
  if (regex) find.toggleRegex();
  find.findInputController.text = pattern;
  for (var i = 0; i < 500; i++) {
    final value = find.value;
    if (value != null && !value.searching && value.option.pattern == pattern) break;
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
  final matches = find.value?.result?.matches ?? const <CodeLineSelection>[];
  find.dispose();
  ctl.dispose();
  return matches;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('find positions', () {
    const text = 'ab cab\n\nxab\nab\n한글ab 끝ab\n';

    test('plain matches, including at line start and end, match the original positions', () async {
      final got = await findAll(text, 'ab');
      expect(got, referenceMatches(text, RegExp(RegExp.escape('ab'), caseSensitive: false)));
      expect(got.length, 6);
    });

    test('a regex match that spans lines', () async {
      final got = await findAll(text, r'ab\n\n?x', regex: true);
      expect(got, referenceMatches(text, RegExp(r'ab\n\n?x', caseSensitive: false, multiLine: true)));
      expect(got.single.baseIndex, 0);
      expect(got.single.extentIndex, 2);
    });

    test('a match that ends exactly at a line end stays on that line', () async {
      final got = await findAll('foo\nbar', 'foo');
      expect(got.single, const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 3));
    });

    test('many matches in a large document', () async {
      final big = List.generate(20000, (i) => 'line $i key=value key').join('\n');
      final sw = Stopwatch()..start();
      final got = await findAll(big, 'key');
      sw.stop();
      expect(got.length, 40000);
      expect(got.last, referenceMatches('${'line 19999 key=value key'}', RegExp('key')).last.copyWith(
        baseIndex: 19999,
        extentIndex: 19999,
      ));
      // ignore: avoid_print
      print('40,000 matches in 20,000 lines: ${sw.elapsedMilliseconds} ms');
    });
  });
}
