// [daylight] Whole word, a custom regular expression builder and a replacement builder for CodeFindController.

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

/// Words include Hangul, and the pattern `\w` means that too (top-level: it is sent to the find isolate).
RegExp? hangulWords(CodeFindOption o) {
  const word = r'A-Za-z0-9_가-힣';
  var source = o.regex ? o.pattern.replaceAll(r'\w', '[$word]') : RegExp.escape(o.pattern);
  if (o.wholeWord) source = '(?<![$word])(?:$source)(?![$word])';
  return RegExp(source, caseSensitive: o.caseSensitive);
}

/// `$1`… in the replace input.
String groups(Match m, String replacement, CodeFindOption o) =>
    o.regex ? replacement.replaceAllMapped(RegExp(r'\$(\d)'), (g) => m[int.parse(g[1]!)] ?? '') : replacement;

class _Found {
  _Found(this.editing, this.find);

  final CodeLineEditingController editing;
  final CodeFindController find;

  int get count => find.value?.result?.matches.length ?? 0;

  Future<void> settle() async {
    for (var i = 0; i < 200 && (find.value?.searching ?? true); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<_Found> search(
    String text,
    String pattern, {
    bool regex = false,
    bool wholeWord = false,
    bool builders = false,
  }) async {
    final editing = CodeLineEditingController.fromText(text);
    final find = CodeFindController(editing);
    addTearDown(find.dispose);
    if (builders) {
      find.regExpBuilder = hangulWords;
      find.replacementBuilder = groups;
    }
    find.findMode();
    if (regex) find.toggleRegex();
    if (wholeWord) find.toggleWholeWord();
    find.findInputController.text = pattern;
    final found = _Found(editing, find);
    await found.settle();
    return found;
  }

  test('whole word with the default expression uses \\b', () async {
    final s = await search('cat concat cat_x (cat)', 'cat', wholeWord: true);
    expect(s.count, 2);
    expect(s.find.value!.option.wholeWord, isTrue);
    s.find.toggleWholeWord();
    await s.settle();
    expect(s.count, 4);
  });

  test('a regular expression builder decides what is found, in the find isolate', () async {
    final plain = await search('함수 함수를 (함수)', '함수', wholeWord: true);
    expect(plain.count, 0, reason: r'\b never matches next to Hangul: it is not a word character there');
    final custom = await search('함수 함수를 (함수)', '함수', wholeWord: true, builders: true);
    expect(custom.count, 2);
    final word = await search('이름=홍길동', r'\w+', regex: true, builders: true);
    expect(word.count, 2);
  });

  test('replace all expands groups per match and is one undo step', () async {
    final s = await search('a=1\nb=2\nkeep', r'(\w)=(\d)', regex: true, builders: true);
    s.find.replaceInputController.text = r'$2:$1';
    s.find.replaceAllMatches();
    expect(s.editing.text, '1:a\n2:b\nkeep');
    s.editing.undo();
    expect(s.editing.text, 'a=1\nb=2\nkeep');
  });

  test('replace one expands the current match', () async {
    final s = await search('x=1 y=2', r'(\w)=(\d)', regex: true, builders: true);
    s.find.replaceInputController.text = r'$2$1';
    s.find.replaceMatch();
    expect(s.editing.text, anyOf('1x y=2', 'x=1 2y'));
  });

  test('without builders the replace input is used as is (unchanged behaviour)', () async {
    final s = await search('a=1 b=2', r'(\w)=(\d)', regex: true);
    s.find.replaceInputController.text = r'$1';
    s.find.replaceAllMatches();
    expect(s.editing.text, r'$1 $1');
  });

  test('wholeWord is part of the option value', () {
    const a = CodeFindOption(pattern: 'x', caseSensitive: false, regex: false);
    expect(a.wholeWord, isFalse);
    expect(a.copyWith(wholeWord: true) == a, isFalse);
    expect(a.copyWith(wholeWord: true).copyWith(pattern: 'y').wholeWord, isTrue);
  });
}
