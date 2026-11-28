part of re_editor;

class _CodeLineSegmentQuckLineCount extends CodeLineSegment {

  late int _lineCount;

  _CodeLineSegmentQuckLineCount({
    required super.codeLines,
    required super.dirty,
  }) {
    _lineCount = super.lineCount;
  }

  /// [daylight] The same lines with a known line count: no need to fold over them again.
  _CodeLineSegmentQuckLineCount.known({
    required super.codeLines,
    required super.dirty,
    required int lineCount,
  }) : _lineCount = lineCount;

  @override
  int get lineCount => _lineCount;

  @override
  set length(int newLength) {
    super.length = newLength;
    _lineCount = super.lineCount;
  }

  @override
  void add(CodeLine element) {
    super.add(element);
    // [daylight] Count the new line only, instead of folding over the whole segment again.
    _lineCount += element.lineCount;
  }

  @override
  void operator []=(int index, CodeLine value) {
    final int previous = this[index].lineCount;
    super[index] = value;
    _lineCount += value.lineCount - previous;
  }
  
}
