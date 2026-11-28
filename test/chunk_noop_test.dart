import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> waitFor(bool Function() done) async {
    for (var i = 0; i < 300 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  test('the no-op analyzer gives no chunks and keeps none after edits', () async {
    final ctl = CodeLineEditingController.fromText('void a() {\n  b();\n}\n');
    final chunks = CodeChunkController(ctl, const NonCodeChunkAnalyzer());
    ctl.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
    ctl.replaceSelection('x');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(chunks.value, isEmpty);
    chunks.dispose();
    ctl.dispose();
  });

  test('the default analyzer still finds chunks and follows edits', () async {
    final ctl = CodeLineEditingController.fromText('void a() {\n  b();\n}\n');
    final chunks = CodeChunkController(ctl, const DefaultCodeChunkAnalyzer());
    await waitFor(() => chunks.value.isNotEmpty);
    expect(chunks.value, const [CodeChunk(0, 2)]);
    ctl.text = 'void a() {\n  b();\n  c();\n}\n';
    await waitFor(() => chunks.value.isNotEmpty && chunks.value.first.end == 3);
    expect(chunks.value, const [CodeChunk(0, 3)]);
    chunks.dispose();
    ctl.dispose();
  });
}
