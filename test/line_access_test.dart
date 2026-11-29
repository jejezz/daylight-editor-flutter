import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

/// daylight (P5): CodeLines keeps segment start indexes for `length` and `[i]`.
void main() {
  test('index access and length match the lines after building and after edits', () {
    final lines = CodeLines.fromText(List.generate(5000, (i) => 'l$i').join('\n'));
    expect(lines.length, 5000);
    for (final i in [0, 1, 255, 256, 257, 2999, 4999]) {
      expect(lines[i].text, 'l$i');
    }
    expect(() => lines[5000], throwsRangeError);

    lines.add(const CodeLine('tail'));
    expect(lines.length, 5001);
    expect(lines[5000].text, 'tail');
    lines.addAll(const [CodeLine('a'), CodeLine('b')]);
    expect(lines.length, 5003);
    expect(lines[5002].text, 'b');

    final other = CodeLines.fromText('x\ny\nz');
    lines.addFrom(other, 1);
    expect(lines.length, 5005);
    expect([lines[5003].text, lines[5004].text], ['y', 'z']);

    lines[10] = const CodeLine('changed');
    expect(lines[10].text, 'changed');
    expect(lines[11].text, 'l11');

    final sub = lines.sublines(250, 260);
    expect(sub.length, 10);
    expect([sub[0].text, sub[9].text], ['l250', 'l259']);

    lines.clear();
    expect(lines.length, 0);
    expect(lines.isEmpty, isTrue);
  });

  test('a controller edit far down keeps every line where it was', () {
    final ctl = CodeLineEditingController.fromText(List.generate(3000, (i) => 'l$i').join('\n'));
    ctl.selection = const CodeLineSelection.collapsed(index: 2000, offset: 0);
    ctl.replaceSelection('new\n');
    final lines = ctl.codeLines;
    expect(lines.length, 3001);
    expect(
      [lines[1999].text, lines[2000].text, lines[2001].text, lines[3000].text],
      ['l1999', 'new', 'l2000', 'l2999'],
    );
    ctl.dispose();
  });
}
