import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

/// The line count every segment caches must match a full recount after edits, folds and copies.
int recount(CodeLines lines) {
  var n = 0;
  for (var i = 0; i < lines.length; i++) {
    n += lines[i].lineCount;
  }
  return n;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('cached line counts stay right through edits in a multi-segment document', () {
    final text = List.generate(2000, (i) => i % 10 == 0 ? 'f$i() {' : (i % 10 == 9 ? '}' : '  line $i')).join('\n');
    final ctl = CodeLineEditingController.fromText(text);
    expect(ctl.codeLines.lineCount, 2000);

    ctl.selection = const CodeLineSelection.collapsed(index: 1000, offset: 0);
    ctl.replaceSelection('x');
    expect(ctl.codeLines.lineCount, 2000);
    ctl.replaceSelection('a\nb\nc');
    expect(ctl.codeLines.lineCount, 2002);
    expect(ctl.codeLines.lineCount, recount(ctl.codeLines));

    // 접기: 줄이 한 줄 안으로 들어가도 전체 줄 수는 같다.
    ctl.collapseChunk(500, 509);
    expect(ctl.codeLines.length, 2002 - 8);
    expect(ctl.codeLines.lineCount, 2002);
    expect(ctl.codeLines.lineCount, recount(ctl.codeLines));
    ctl.selection = const CodeLineSelection.collapsed(index: 1500, offset: 0);
    ctl.replaceSelection('y\n');
    expect(ctl.codeLines.lineCount, 2003);
    expect(ctl.codeLines.lineCount, recount(ctl.codeLines));
    ctl.expandChunk(500);
    expect(ctl.codeLines.length, 2003);
    expect(ctl.codeLines.lineCount, recount(ctl.codeLines));

    // 지우기와 되돌리기.
    ctl.selection = const CodeLineSelection(baseIndex: 100, baseOffset: 0, extentIndex: 1800, extentOffset: 0);
    ctl.deleteSelection();
    expect(ctl.codeLines.lineCount, 2003 - 1700);
    expect(ctl.codeLines.lineCount, recount(ctl.codeLines));
    ctl.undo();
    expect(ctl.codeLines.lineCount, 2003);
    expect(ctl.text.split('\n').length, 2003);
    ctl.dispose();
  });
}
