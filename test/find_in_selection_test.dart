// [daylight] Find in selection: CodeFindOption.range and CodeFindController.toggleInSelection.

import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

class _Found {
  _Found(this.editing, this.find);

  final CodeLineEditingController editing;
  final CodeFindController find;

  int get count => find.value?.result?.matches.length ?? 0;
  CodeLineSelection? get range => find.value?.option.range;

  Future<void> settle() async {
    for (var i = 0; i < 200 && (find.value?.searching ?? true); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// [text] with lines 1–2 selected (0-based), searching [pattern] in the selection.
  Future<_Found> inSelection(String text, String pattern, {bool regex = false}) async {
    final editing = CodeLineEditingController.fromText(text);
    final find = CodeFindController(editing);
    addTearDown(find.dispose);
    editing.selection = CodeLineSelection(baseIndex: 1, baseOffset: 0, extentIndex: 2, extentOffset: editing.codeLines[2].length);
    find.findMode();
    if (regex) find.toggleRegex();
    find.findInputController.text = pattern;
    final found = _Found(editing, find);
    await found.settle();
    find.toggleInSelection();
    await found.settle();
    return found;
  }

  test('only matches inside the selection are found; turning it off finds all again', () async {
    final s = await inSelection('x\nx x\nx\nx', 'x');
    expect(s.find.value!.option.inSelection, isTrue);
    expect(s.count, 3);
    expect(s.find.value!.result!.matches.every((m) => m.startIndex >= 1 && m.endIndex <= 2), isTrue);
    s.find.toggleInSelection();
    await s.settle();
    expect(s.find.value!.option.inSelection, isFalse);
    expect(s.count, 5);
  });

  test('an empty selection does not turn it on', () async {
    final editing = CodeLineEditingController.fromText('x x');
    final find = CodeFindController(editing);
    addTearDown(find.dispose);
    find.findMode();
    find.toggleInSelection();
    expect(find.value!.option.inSelection, isFalse);
  });

  test('replace all changes only the selection, moves its end, and is one undo step', () async {
    final s = await inSelection('ab\nab ab\nab\nab', 'ab');
    s.find.replaceInputController.text = 'xyz';
    s.find.replaceAllMatches();
    expect(s.editing.text, 'ab\nxyz xyz\nxyz\nab');
    expect(s.range!.end.index, 2);
    expect(s.range!.end.offset, 3, reason: 'the end follows the longer text');
    await s.settle();
    s.find.findInputController.text = 'xyz';
    await s.settle();
    expect(s.count, 3, reason: 'the moved range still covers all of it');
    s.editing.undo();
    expect(s.editing.text, 'ab\nab ab\nab\nab');
  });

  test('replacing one match moves the end too', () async {
    final s = await inSelection('a\na a\na\na', 'a');
    s.find.replaceInputController.text = 'bbb';
    s.find.replaceMatch();
    expect(s.editing.text.split('\n').sublist(1, 3).join('\n').contains('bbb'), isTrue);
    // The selection ended at the end of line 2; whichever match was replaced, it still does.
    expect(s.range!.end.index, 2);
    expect(s.range!.end.offset, s.editing.codeLines[2].length);
  });

  test('works with builders: groups inside the selection only', () async {
    final s = await inSelection('k=1\nk=2\nk=3\nk=4', r'(\w)=(\d)', regex: true);
    s.find.replacementBuilder = (m, r, o) => '${m[2]}:${m[1]}';
    s.find.replaceAllMatches();
    expect(s.editing.text, 'k=1\n2:k\n3:k\nk=4');
  });
}
