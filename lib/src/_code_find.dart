part of re_editor;

class _CodeFindControllerImpl extends ValueNotifier<CodeFindValue?> implements CodeFindController {

  late final CodeLineEditingController _controller;
  late final _IsolateTasker<_CodeFindPayload, CodeFindResult?> _tasker;
  late final TextEditingController _findInputController;
  late final FocusNode _findInputFocusNode;
  late final TextEditingController _replaceInputController;
  late final FocusNode _replaceInputFocusNode;
  late bool _shouldNotUpdateResults;
  late bool _replacingMatch;
  CodeFindRegExpBuilder? _regExpBuilder;
  CodeFindReplacementBuilder? _replacementBuilder;

  _CodeFindControllerImpl(CodeLineEditingController controller, [CodeFindValue? value]) : super(value) {
    _controller = controller is _CodeLineEditingControllerDelegate ? controller.delegate : controller;
    _controller.addListener(_updateResult);
    _tasker = _IsolateTasker<_CodeFindPayload, CodeFindResult?>('CodeFind', _run);
    _findInputController = TextEditingController();
    _findInputController.addListener(_onFindPatternChanged);
    _findInputFocusNode = FocusNode();
    _replaceInputController = TextEditingController();
    _replaceInputFocusNode = FocusNode();
    _shouldNotUpdateResults = false;
    _replacingMatch = false;
    _updateResult();
  }

  @override
  void dispose() {
    super.dispose();
    _controller.removeListener(_updateResult);
    _findInputController.removeListener(_onFindPatternChanged);
    _findInputController.dispose();
    _findInputFocusNode.dispose();
    _replaceInputController.dispose();
    _replaceInputFocusNode.dispose();
    _tasker.close();
  }

  @override
  CodeFindRegExpBuilder? get regExpBuilder => _regExpBuilder;

  @override
  set regExpBuilder(CodeFindRegExpBuilder? builder) {
    if (builder == _regExpBuilder) {
      return;
    }
    _regExpBuilder = builder;
    if (value != null) {
      // Same option, different expression: search again.
      value = value?.copyWith(result: null, searching: true);
      _updateResult();
    }
  }

  @override
  CodeFindReplacementBuilder? get replacementBuilder => _replacementBuilder;

  @override
  set replacementBuilder(CodeFindReplacementBuilder? builder) => _replacementBuilder = builder;

  /// [daylight] The expression for [option]: the builder's, or the option's own.
  static RegExp? _buildRegExp(CodeFindRegExpBuilder? builder, CodeFindOption option) {
    if (builder == null) {
      return option.regExp;
    }
    try {
      return builder(option);
    } on FormatException {
      return null;
    }
  }

  @override
  TextEditingController get findInputController => _findInputController;

  @override
  TextEditingController get replaceInputController => _replaceInputController;

  @override
  FocusNode get findInputFocusNode => _findInputFocusNode;

  @override
  FocusNode get replaceInputFocusNode => _replaceInputFocusNode;

  @override
  List<CodeLineSelection>? get allMatchSelections {
    final List<CodeLineSelection>? matches = value?.result?.matches;
    if (matches == null) {
      return null;
    }
    if (value!.result!.dirty) {
      return null;
    }
    final List<CodeLineSelection> selections = [];
    for (final CodeLineSelection match in matches) {
      final CodeLineSelection? selection = convertMatchToSelection(match);
      if (selection == null) {
        continue;
      }
      selections.add(selection);
    }
    return selections;
  }

  @override
  CodeLineSelection? get currentMatchSelection {
    final CodeLineSelection? currentMatch = value?.result?.currentMatch;
    if (currentMatch == null) {
      return null;
    }
    if (value!.result!.dirty) {
      return null;
    }
    return convertMatchToSelection(currentMatch);
  }

  @override
  void findMode() {
    _findInputFocusNode.requestFocus();
    final String? autoFilled = _autoFilledPattern();
    _findInputController.removeListener(_onFindPatternChanged);
    if (autoFilled != null) {
      _findInputController.value = TextEditingValue(
        text: autoFilled,
        selection: TextSelection(
          baseOffset: 0,
          extentOffset: autoFilled.length
        )
      );
    } else {
      _findInputController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _findInputController.text.length
      );
    }
    _findInputController.addListener(_onFindPatternChanged);
    final CodeFindValue preValue = value ?? const CodeFindValue.empty();
    value = preValue.copyWith(
      option: preValue.option.copyWith(
        pattern: _findInputController.text
      ),
      result: null,
      searching: true
    );
    _updateResult();
  }

  @override
  void replaceMode() {
    _replaceInputFocusNode.requestFocus();
    final String? autoFilled = _autoFilledPattern();
    _findInputController.removeListener(_onFindPatternChanged);
    if (autoFilled != null) {
      _findInputController.value = TextEditingValue(
        text: autoFilled,
        selection: TextSelection(
          baseOffset: 0,
          extentOffset: autoFilled.length
        )
      );
    } else {
      _findInputController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _findInputController.text.length
      );
    }
    _findInputController.addListener(_onFindPatternChanged);
    final CodeFindValue preValue = value ?? const CodeFindValue.empty();
    value = preValue.copyWith(
      option: preValue.option.copyWith(
        pattern: _findInputController.text,
      ),
      replaceMode: true,
      result: null,
      searching: true
    );
    _updateResult();
  }

  @override
  void focusOnFindInput() {
    _findInputFocusNode.requestFocus();
    _findInputController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _findInputController.text.length
    );
  }

  @override
  void focusOnReplaceInput() {
    _replaceInputFocusNode.requestFocus();
    _replaceInputController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _replaceInputController.text.length
    );
  }

  @override
  void toggleMode() {
    final CodeFindValue? preValue = value;
    if (preValue == null) {
      return;
    }
    value = preValue.copyWith(
      replaceMode: !preValue.replaceMode,
      result: preValue.result
    );
  }

  @override
  void close() {
    value = null;
  }

  @override
  void toggleRegex() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    value = value?.copyWith(
      option: option.copyWith(
        regex: !option.regex,
      ),
      result: null,
      searching: true
    );
    _updateResult();
  }

  @override
  void toggleWholeWord() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    value = value?.copyWith(
      option: option.copyWith(
        wholeWord: !option.wholeWord,
      ),
      result: null,
      searching: true
    );
    _updateResult();
  }

  @override
  void toggleInSelection() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    final CodeFindOption newOption;
    if (option.inSelection) {
      newOption = option.copyWith(clearRange: true);
    } else {
      final CodeLineSelection selection = _controller.unfoldLineSelection;
      if (selection.isCollapsed) {
        return;
      }
      final CodeLinePosition start = selection.start, end = selection.end;
      newOption = option.copyWith(range: CodeLineSelection(
        baseIndex: start.index,
        baseOffset: start.offset,
        extentIndex: end.index,
        extentOffset: end.offset,
      ));
    }
    value = value?.copyWith(
      option: newOption,
      result: null,
      searching: true
    );
    _updateResult();
  }

  @override
  void toggleCaseSensitive() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    value = value?.copyWith(
      option: option.copyWith(
        caseSensitive: !option.caseSensitive,
      ),
      result: null,
      searching: true
    );
    _updateResult();
  }

  @override
  void previousMatch() {
    final CodeFindResult? result = value?.result;
    if (result == null || result.dirty) {
      return;
    }
    final CodeFindValue newValue = value!.copyWith(
      result: result.previous
    );
    _expandChunkIfNeeded(newValue);
    value = newValue;
    if (result.matches.length == 1) {
      final CodeLineSelection? selection = currentMatchSelection;
      if (selection != null) {
        _controller.makePositionCenterIfInvisible(selection.start);
      }
    }
  }

  @override
  void nextMatch() {
    final CodeFindResult? result = value?.result;
    if (result == null || result.dirty) {
      return;
    }
    final CodeFindValue newValue = value!.copyWith(
      result: result.next
    );
    _expandChunkIfNeeded(newValue);
    value = newValue;
    if (result.matches.length == 1) {
      final CodeLineSelection? selection = currentMatchSelection;
      if (selection != null) {
        _controller.makePositionCenterIfInvisible(selection.start);
      }
    }
  }

  @override
  void replaceMatch() {
    final CodeFindResult? result = value?.result;
    if (result == null || result.dirty) {
      return;
    }
    if (currentMatchSelection == null) {
      _expandChunkIfNeeded(value!);
    }
    final CodeLineSelection? selection = currentMatchSelection;
    if (selection == null) {
      return;
    }
    _replacingMatch = true;
    final CodeLines preCodeLines = _controller.codeLines;
    final String replacement = _replacementFor(selection, result.option);
    final _RangeEnd? rangeEnd = _rangeEndBefore(result.option);
    final String preText = rangeEnd == null ? '' : _controller.text;
    _controller.replaceSelection(replacement, selection);
    final CodeFindOption option = rangeEnd == null
        ? value!.option
        : _movedRange(value!.option, rangeEnd, _controller.text.length - preText.length);
    final CodeFindValue newValue = value!.copyWith(
      option: option,
      result: result.next.copyWith(
        dirty: !preCodeLines.equals(_controller.codeLines)
      )
    );
    _expandChunkIfNeeded(newValue);
    value = newValue;
    _replacingMatch = false;
  }

  @override
  void replaceAllMatches() {
    final CodeFindResult? result = value?.result;
    if (result == null || result.matches.isEmpty || result.dirty) {
      return;
    }
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    final RegExp? regExp = _buildRegExp(_regExpBuilder, option);
    if (regExp == null) {
      return;
    }
    _replacingMatch = true;
    final CodeLines preCodeLine = _controller.codeLines;
    final String replacement = _replaceInputController.text;
    final CodeFindReplacementBuilder? builder = _replacementBuilder;
    final _RangeEnd? rangeEnd = _rangeEndBefore(option);
    if (rangeEnd == null) {
      if (builder == null) {
        _controller.replaceAll(regExp, replacement);
      } else {
        _controller.replaceAllMapped(regExp, (match) => builder(match, replacement, option));
      }
    } else {
      // Only matches inside the range; the others stay as they are.
      final int from = _offsetOf(rangeEnd.text, option.range!.start, rangeEnd.lineBreak);
      int delta = 0;
      _controller.replaceAllMapped(regExp, (match) {
        if (match.start < from || match.end > rangeEnd.offset || match.end == match.start) {
          return match[0]!;
        }
        final String r = builder == null ? replacement : builder(match, replacement, option);
        delta += r.length - (match.end - match.start);
        return r;
      });
      value = value?.copyWith(option: _movedRange(option, rangeEnd, delta), result: value?.result);
    }
    value = value?.copyWith(
      result: result.copyWith(
        option: value?.option,
        dirty: !preCodeLine.equals(_controller.codeLines)
      )
    );
    _replacingMatch = false;
  }

  /// [daylight] The range end as an offset into the editor text (with its line breaks), before a replace.
  _RangeEnd? _rangeEndBefore(CodeFindOption option) {
    final CodeLineSelection? range = option.range;
    if (range == null) {
      return null;
    }
    final String text = _controller.text;
    final String lineBreak = _controller.options.lineBreak.value;
    return _RangeEnd(text, lineBreak, _offsetOf(text, range.end, lineBreak));
  }

  /// [daylight] [option] with its range end moved by [delta] characters, read against the text after the replace.
  CodeFindOption _movedRange(CodeFindOption option, _RangeEnd before, int delta) {
    final CodeLineSelection range = option.range!;
    final CodeLinePosition end = _positionOf(_controller.text, before.offset + delta, before.lineBreak);
    return option.copyWith(range: CodeLineSelection(
      baseIndex: range.start.index,
      baseOffset: range.start.offset,
      extentIndex: end.index,
      extentOffset: end.offset,
    ));
  }

  static int _offsetOf(String text, CodeLinePosition position, String lineBreak) {
    int start = 0;
    for (int line = 0; line < position.index; line++) {
      final int next = text.indexOf(lineBreak, start);
      if (next < 0) {
        return text.length;
      }
      start = next + lineBreak.length;
    }
    return min(start + position.offset, text.length);
  }

  static CodeLinePosition _positionOf(String text, int offset, String lineBreak) {
    int line = 0, start = 0;
    while (true) {
      final int next = text.indexOf(lineBreak, start);
      if (next < 0 || next >= offset) {
        break;
      }
      line++;
      start = next + lineBreak.length;
    }
    return CodeLinePosition(index: line, offset: max(0, offset - start));
  }

  /// [daylight] The text for one match: the replace input, or the builder's text for the match at [selection]
  /// (matched again on its lines, so earlier text on the line is still seen by look-behinds).
  String _replacementFor(CodeLineSelection selection, CodeFindOption option) {
    final String replacement = _replaceInputController.text;
    final CodeFindReplacementBuilder? builder = _replacementBuilder;
    if (builder == null) {
      return replacement;
    }
    final RegExp? regExp = _buildRegExp(_regExpBuilder, option);
    if (regExp == null) {
      return replacement;
    }
    final CodeLines lines = _controller.codeLines;
    final String text = [
      for (int i = selection.startIndex; i <= selection.endIndex && i < lines.length; i++) lines[i].text,
    ].join(TextLineBreak.lf.value);
    final Match? match = regExp.matchAsPrefix(text, selection.startOffset);
    return match == null ? replacement : builder(match, replacement, option);
  }

  @override
  CodeLineSelection? convertMatchToSelection(CodeLineSelection match) {
    final CodeLineIndex baseIndex = _controller.lineIndex2Index(match.baseIndex);
    if (baseIndex.chunkIndex >= 0) {
      // This match is in a collapsed chunk, invisble
      return null;
    }
    final CodeLineIndex extentIndex;
    if (match.isSameLine) {
      extentIndex = baseIndex;
    } else {
      extentIndex = _controller.lineIndex2Index(match.extentIndex);
    }
    if (extentIndex.chunkIndex >= 0) {
      // This match is in a collapsed chunk, invisble
      return null;
    }
    return match.copyWith(
      baseIndex: baseIndex.index,
      extentIndex: extentIndex.index
    );
  }

  void _onFindPatternChanged() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    if (_findInputController.text == option.pattern) {
      return;
    }
    value = value?.copyWith(
      option: option.copyWith(
        pattern: _findInputController.text,
      ),
      result: null,
      searching: true
    );
    _updateResult();
  }

  String? _autoFilledPattern() {
    final CodeLineSelection selection = _controller.selection;
    if (selection.isCollapsed || !selection.isSameLine) {
      return null;
    }
    return _controller.selectedText;
  }

  void _updateResult() {
    if (_shouldNotUpdateResults) {
      return;
    }
    final CodeFindOption? option = value?.option;
    if (option == null || option.pattern.isEmpty) {
      value = value?.copyWith(
        result: null,
        searching: false
      );
      return;
    }
    final bool optionChanged = value?.result?.option != option;
    if (!optionChanged && _controller.codeLines.equals(value?.result?.codeLines)) {
      value = value?.copyWith(
        result: value?.result,
        searching: false
      );
      return;
    }
    final _CodeFindPayload payload = _CodeFindPayload(
      codeLines: _controller.codeLines,
      selection: _controller.unfoldLineSelection,
      option: option,
      forwardMatch: !_replacingMatch,
      regExpBuilder: _regExpBuilder,
    );
    _tasker.run(payload, (result) {
      if (option == value?.option) {
        final CodeFindValue newValue = value!.copyWith(
          result: result,
          searching: false
        );
        if (optionChanged) {
          _expandChunkIfNeeded(newValue);
        }
        value = newValue;
      } else {
        value = value?.copyWith(
          result: null,
          searching: false
        );
      }
    });
  }

  void _expandChunkIfNeeded(CodeFindValue value) {
    _shouldNotUpdateResults = true;
    final CodeLineSelection? match = value.result?.currentMatch;
    if (match != null) {
      _expandChunkIfSelectionInvisible(match);
    }
    _shouldNotUpdateResults = false;
  }

  void _expandChunkIfSelectionInvisible(CodeLineSelection match) {
    if (match.isSameLine) {
      final CodeLineIndex start = _controller.lineIndex2Index(match.startIndex);
      if (start.chunkIndex < 0) {
        return;
      }
      _controller.expandChunk(start.index);
    } else {
      final CodeLineIndex start = _controller.lineIndex2Index(match.startIndex);
      final CodeLineIndex end = _controller.lineIndex2Index(match.endIndex);
      if (start.chunkIndex >= 0) {
        _controller.expandChunk(start.index);
      } else if (end.chunkIndex >= 0) {
        _controller.expandChunk(end.index);
      } else {
        return;
      }
    }
    // If the selection is in a nested chunk, we should expand the chunk from outside one by one
    _expandChunkIfSelectionInvisible(match);
  }

  @pragma('vm:entry-point')
  static CodeFindResult? _run(_CodeFindPayload payload) {
    final RegExp? regExp = _buildRegExp(payload.regExpBuilder, payload.option);
    if (regExp == null) {
      return null;
    }
    final List<String> rawCodeLines = payload.codeLines.toList().fold([], (previousValue, element) {
      previousValue.addAll(element.flat());
      return previousValue;
    });
    final Iterable<Match> matches = regExp.allMatches(rawCodeLines.join(TextLineBreak.lf.value));
    if (matches.isEmpty) {
      return null;
    }
    List<CodeLineSelection> selections = [];
    // [daylight] Matches come in order, so positions are found by walking the lines once
    // (lines + matches) instead of counting from the first line for every match (matches x lines).
    final _LinePositions positions = _LinePositions(rawCodeLines);
    for (final Match match in matches) {
      final CodeLinePosition start = positions.find(match.start);
      final CodeLinePosition end = positions.find(match.end);
      selections.add(CodeLineSelection(
        baseIndex: start.index,
        baseOffset: start.offset,
        extentIndex: end.index,
        extentOffset: end.offset
      ));
    }
    // [daylight] Find in selection: only matches inside the range.
    final CodeLineSelection? range = payload.option.range;
    if (range != null) {
      selections = [
        for (final CodeLineSelection s in selections)
          if (!_before(s.start, range.start) && !_before(range.end, s.end)) s
      ];
      if (selections.isEmpty) {
        return null;
      }
    }
    int index;
    if (payload.forwardMatch) {
      index = selections.length - 1;
      for (; index > 0; index--) {
        if (selections[index].contains(payload.selection)) {
          break;
        }
        if (selections[index].endIndex < payload.selection.startIndex) {
          break;
        }
        if (selections[index].endIndex == payload.selection.startIndex &&
          selections[index].endOffset <= payload.selection.startOffset) {
          break;
        }
      }
    } else {
      index = 0;
      for (; index < selections.length; index++) {
        if (selections[index].contains(payload.selection)) {
          break;
        }
        if (selections[index].startIndex > payload.selection.endIndex) {
          break;
        }
        if (selections[index].startIndex == payload.selection.endIndex &&
          selections[index].startOffset >= payload.selection.endOffset) {
          break;
        }
      }
    }
    return CodeFindResult(
      index: max(min(index, selections.length - 1), 0),
      matches: selections,
      option: payload.option,
      codeLines: payload.codeLines,
      dirty: false
    );
  }

}

/// [daylight] Whether [a] comes before [b].
bool _before(CodeLinePosition a, CodeLinePosition b) => a.index < b.index || (a.index == b.index && a.offset < b.offset);

/// [daylight] The range end before a replace: the editor text then, its line break, and the end offset in it.
class _RangeEnd {

  final String text;
  final String lineBreak;
  final int offset;

  const _RangeEnd(this.text, this.lineBreak, this.offset);

}

class _CodeFindPayload {

  final CodeLines codeLines;
  final CodeLineSelection selection;
  final CodeFindOption option;
  final bool forwardMatch;
  final CodeFindRegExpBuilder? regExpBuilder;

  const _CodeFindPayload({
    required this.codeLines,
    required this.selection,
    required this.option,
    required this.forwardMatch,
    this.regExpBuilder,
  });

}

/// [daylight] Finds line positions for increasing offsets in one forward walk.
///
/// Same result as the original `_findPosition`: an offset at the end of a line belongs to that line,
/// and an offset past the end gives the line count with offset -1. Offsets may repeat or go back a
/// little (a match end and the next match start); going back restarts the walk from the first line.
class _LinePositions {

  _LinePositions(this._lines);

  final List<String> _lines;
  int _line = 0;
  int _lineStart = 0;

  CodeLinePosition find(int index) {
    if (index < _lineStart) {
      _line = 0;
      _lineStart = 0;
    }
    while (_line < _lines.length) {
      final int end = _lineStart + _lines[_line].length;
      if (index <= end) {
        return CodeLinePosition(index: _line, offset: index - _lineStart);
      }
      _lineStart = end + 1;
      _line++;
    }
    return CodeLinePosition(index: _line, offset: -1);
  }

}
