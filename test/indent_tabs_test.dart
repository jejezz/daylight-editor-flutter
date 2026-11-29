// [daylight] Tab indentation: CodeLineOptions.useTabs, options that change later, tabs counted as indentation.

import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

void main() {
  CodeLineEditingController controller(String text, {bool tabs = false, int size = 2}) =>
      CodeLineEditingController.fromText(text, CodeLineOptions(indentSize: size, useTabs: tabs));

  test('spaces as before', () {
    final c = controller('a');
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    c.applyIndent();
    expect(c.text, '  a');
    expect(const CodeLineOptions(indentSize: 4).indent, '    ');
  });

  test('tabs: Tab inserts a tab; indenting and outdenting lines adds and removes one', () {
    final c = controller('a\nb', tabs: true);
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    c.applyIndent();
    expect(c.text, '\ta\nb');
    c.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 1, extentOffset: 1);
    c.applyIndent();
    expect(c.text, '\t\ta\n\tb');
    c.applyOutdent();
    expect(c.text, '\ta\nb');
  });

  test('options can change on an existing controller', () {
    final c = controller('x');
    expect(c.options.useTabs, isFalse);
    c.options = c.options.copyWith(useTabs: true);
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    c.applyIndent();
    expect(c.text, '\tx');
    expect(c.options, const CodeLineOptions(useTabs: true));
  });

  test('outdent with spaces removes a leading tab whole; with tabs it removes up to one indent of spaces', () {
    final spaces = controller('\t  a', size: 4);
    spaces.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 4);
    spaces.applyOutdent();
    expect(spaces.text, '  a');
    final tabs = controller('      a', tabs: true, size: 4);
    tabs.selection = const CodeLineSelection(baseIndex: 0, baseOffset: 0, extentIndex: 0, extentOffset: 7);
    tabs.applyOutdent();
    expect(tabs.text, '  a');
  });

  test('Enter keeps tab indentation, with one more tab inside braces', () {
    final c = controller('\tif (x) {}', tabs: true);
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 9);
    c.applyNewLine();
    expect(c.text, '\tif (x) {\n\t\t\n\t}');
    final plain = controller('\tvalue', tabs: true);
    plain.selection = const CodeLineSelection.collapsed(index: 0, offset: 6);
    plain.applyNewLine();
    expect(plain.text, '\tvalue\n\t');
  });

  test('Home goes to the first character after leading tabs', () {
    final c = controller('\t\tcode');
    c.selection = const CodeLineSelection.collapsed(index: 0, offset: 6);
    c.moveCursorToLineStart();
    expect(c.selection.extentOffset, 2);
  });
}
