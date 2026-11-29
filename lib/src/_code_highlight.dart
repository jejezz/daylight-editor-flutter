part of re_editor;

class _CodeHighlighter extends ValueNotifier<List<_HighlightResult>> {

  final BuildContext _context;
  final _CodeParagraphProvider _provider;
  final _CodeHighlightEngine _engine;

  CodeLineEditingController _controller;
  CodeHighlightTheme? _theme;

  // daylight (P2): windowed highlighting (CodeHighlightTheme.windowAbove).
  /// The line [value] starts at (0 when the whole document is highlighted).
  int _resultStart = 0;

  /// The line range being or last highlighted. [_windowEnd] is -1 for the whole document.
  int _windowStart = 0;
  int _windowEnd = -1;

  /// Lines built (drawn) since the last window check.
  int _seenMin = -1;
  int _seenMax = -1;
  bool _checkScheduled = false;
  int _run = 0;

  _CodeHighlighter({
    required BuildContext context,
    required CodeLineEditingController controller,
    CodeHighlightTheme? theme,
  }) : _context = context,
    _provider = _CodeParagraphProvider(),
    _controller = controller,
    _theme = theme,
    _engine = _CodeHighlightEngine(theme),
    super(const []) {
    _controller.addListener(_onCodesChanged);
    _processHighlight();
  }

  set controller(CodeLineEditingController value) {
    if (_controller == value) {
      return;
    }
    _controller.removeListener(_onCodesChanged);
    _controller = value;
    _controller.addListener(_onCodesChanged);
    _processHighlight();
  }

  set theme(CodeHighlightTheme? value) {
    if (_theme == value) {
      return;
    }
    _theme = value;
    _engine.theme = value;
    _processHighlight();
  }

  IParagraph build({
    required int index,
    required TextStyle style,
    required double maxWidth,
    int? maxLengthSingleLineRendering,
  }) {
    if (_windowed) {
      _seenMin = _seenMin < 0 || index < _seenMin ? index : _seenMin;
      _seenMax = index > _seenMax ? index : _seenMax;
      if (!_checkScheduled) {
        _checkScheduled = true;
        SchedulerBinding.instance.addPostFrameCallback((_) => _checkWindow());
      }
    }
    _provider.updateBaseStyle(style);
    _provider.updateMaxLengthSingleLineRendering(maxLengthSingleLineRendering);
    return _provider.build(_controller.buildTextSpan(
      context: _context,
      index: index,
      textSpan: _buildSpan(index, style),
      style: style
    ), maxWidth);
  }

  void clearCache() {
    _provider.clearCache();
  }

  @override
  void dispose() {
    _controller.removeListener(_onCodesChanged);
    _engine.dispose();
    super.dispose();
  }

  TextSpan _buildSpan(int index, TextStyle style) {
    final String text = _controller.codeLines[index].text;
    final int local = index - _resultStart;
    if (local < 0 || local >= value.length) {
      return TextSpan(
        text: text,
        style: style
      );
    }
    final _HighlightResult result = value[local];
    if (result.nodes.isEmpty) {
      return TextSpan(
        text: text,
        style: style
      );
    }
    if (result.source == text) {
      return _buildSpanFromNodes(result.nodes, style);
    }
    // Diff the changes and reuse node to avoid style blink.
    final List<_HighlightNode> startNodes = [];
    int start = 0;
    int end = text.length;
    for (int i = 0; i < result.nodes.length && start < end; i++) {
      final String value = result.nodes[i].value;
      if (text.startsWith(value, start)) {
        startNodes.add(result.nodes[i]);
        start += value.length;
      } else {
        break;
      }
    }
    final List<_HighlightNode> endNodes = [];
    for (int i = result.nodes.length - 1; i >= 0 && start < end; i--) {
      final String value = result.nodes[i].value;
      if (text.substring(start, end).endsWith(value)) {
        endNodes.insert(0, result.nodes[i]);
        end -= value.length;
      } else {
        break;
      }
    }
    final _HighlightNode? midNode;
    if (startNodes.isEmpty) {
      midNode = _HighlightNode(text.substring(start, end), result.nodes[0].className);
    } else if (startNodes.length < result.nodes.length) {
      midNode = _HighlightNode(text.substring(start, end), result.nodes[startNodes.length].className);
    } else if (end > start){
      midNode = _HighlightNode(text.substring(start, end), result.nodes.last.className);
    } else {
      midNode = null;
    }
    return _buildSpanFromNodes([
      ...startNodes,
      if (midNode != null)
        midNode,
      ...endNodes
    ], style);
  }

  TextSpan _buildSpanFromNodes(List<_HighlightNode> nodes, TextStyle baseStyle) {
    return TextSpan(
      children: nodes.map((e) => TextSpan(
          text: e.value,
          style: _findStyle(e.className)
        )).toList(),
      style: baseStyle
    );
  }

  TextStyle? _findStyle(String? className) {
    if (className == null) {
      return null;
    }
    while(true) {
      final TextStyle? style = _theme?.theme[className];
      if (style != null) {
        return style;
      }
      final int pieceIndex = className!.indexOf('-');
      if (pieceIndex < 0) {
        break;
      }
      className = className.substring(pieceIndex + 1);
      if (className.isEmpty) {
        break;
      }
    }
    return null;
  }

  void _onCodesChanged() {
    if (_controller.preValue?.codeLines == _controller.codeLines) {
      return;
    }
    _processHighlight();
  }

  bool get _windowed {
    final int? above = _theme?.windowAbove;
    return above != null && _controller.codeLines.length > above;
  }

  /// After a frame: if the drawn lines came near the edge of the highlighted window, move it.
  void _checkWindow() {
    _checkScheduled = false;
    if (!_windowed || _seenMin < 0) {
      return;
    }
    final int first = _seenMin, last = _seenMax;
    _seenMin = _seenMax = -1;
    final int margin = (_theme!.windowLines ~/ 3).clamp(1, 1 << 30);
    final int length = _controller.codeLines.length;
    final bool coversStart = _windowStart == 0 || first - _windowStart >= margin;
    final bool coversEnd = _windowEnd >= length || _windowEnd - last >= margin;
    if (_windowEnd >= 0 && coversStart && coversEnd && first >= _windowStart && last < _windowEnd) {
      return;
    }
    _highlightAround(first, last);
  }

  void _highlightAround(int first, int last) {
    final int length = _controller.codeLines.length;
    final int lines = _theme!.windowLines;
    final int start = (first - lines).clamp(0, length);
    final int end = (last + 1 + lines).clamp(start, length);
    _windowStart = start;
    _windowEnd = end;
    final int run = ++_run;
    _engine.run(_controller.codeLines.sublines(start, end), (result) {
      if (run != _run) {
        return;
      }
      _resultStart = start;
      value = result;
    });
  }

  void _processHighlight() {
    if (_windowed) {
      // An edit or a new theme: the same window again (the first time, the top of the document).
      final int first = _windowEnd < 0 ? 0 : _windowStart + (_windowStart == 0 ? 0 : _theme!.windowLines);
      final int last = _windowEnd < 0 ? 0 : (_windowEnd - 1 - _theme!.windowLines).clamp(first, 1 << 30);
      _highlightAround(first, last);
      return;
    }
    _windowStart = 0;
    _windowEnd = -1;
    final int run = ++_run;
    _engine.run(_controller.codeLines, (result) {
      if (run != _run) {
        return;
      }
      _resultStart = 0;
      value = result;
    });
  }

}

class _CodeHighlightEngine {

  late final _IsolateTasker<_HighlightPayload, List<_HighlightResult>> _tasker;

  Highlight? _highlight;
  CodeHighlightTheme? _theme;

  _CodeHighlightEngine(final CodeHighlightTheme? theme) {
    this.theme = theme;
    _tasker = _IsolateTasker<_HighlightPayload, List<_HighlightResult>>('CodeHighlightEngine', _run);
  }

  set theme(CodeHighlightTheme? value) {
    if (_theme == value) {
      return;
    }
    _theme = value;
    final Map<String, CodeHighlightThemeMode>? modes = _theme?.languages;
    if (modes == null) {
      _highlight = null;
    } else {
      final Highlight highlight = Highlight();
      highlight.registerLanguages(modes.map((key, value) => MapEntry(key, value.mode)));
      for (final HLPlugin plugin in _theme!.plugins) {
        highlight.addPlugin(plugin);
      }
      _highlight = highlight;
    }
  }

  void dispose() {
    _tasker.close();
  }

  void run(CodeLines codes, IsolateCallback<List<_HighlightResult>> callback) {
    final Highlight? highlight = _highlight;
    if (highlight == null) {
      callback(const []);
      return;
    }
    final Map<String, CodeHighlightThemeMode>? modes = _theme?.languages;
    if (modes == null) {
      callback(const []);
      return;
    }
    _tasker.run(_HighlightPayload(
      highlight: highlight,
      codes: codes,
      languages: modes.keys.toList(),
      maxSizes: modes.values.map((e) => e.maxSize).toList(),
      maxLineLengths: modes.values.map((e) => e.maxLineLength).toList(),
    ), callback);
  }

  @pragma('vm:entry-point')
  static List<_HighlightResult> _run(_HighlightPayload payload) {
    final CodeLines codeLines = payload.codes;
    final int maxSize = payload.maxSizes.reduce(min);
    final int maxLineLength = payload.maxLineLengths.reduce(min);
    // Evalaute performance
    bool canHighlight = true;
    int total = 0;
    // daylight (P5): walk the segments instead of `codeLines[i]` per line.
    outer:
    for (final CodeLineSegment segment in codeLines.segments) {
      for (final CodeLine line in segment.codeLines) {
        final int length = line.length;
        if (length > maxLineLength || total > maxSize) {
          canHighlight = false;
          break outer;
        }
        total += length;
      }
    }
    final String code = payload.codes.asString(TextLineBreak.lf, false);
    final HighlightResult result;
    if (!canHighlight) {
      result = payload.highlight.justTextHighlightResult(code);
    } else if (payload.languages.length == 1) {
      result = payload.highlight.highlight(code: code, language: payload.languages.first);
    } else {
      result = payload.highlight.highlightAuto(code, payload.languages);
    }
    final _HighlightLineRenderer renderer = _HighlightLineRenderer();
    result.render(renderer);
    return renderer.lineResults;
  }

}

class _HighlightPayload {

  final Highlight highlight;
  final CodeLines codes;
  final List<String> languages;
  final List<int> maxSizes;
  final List<int> maxLineLengths;

  const _HighlightPayload({
    required this.highlight,
    required this.codes,
    required this.languages,
    required this.maxSizes,
    required this.maxLineLengths,
  });

}

class _HighlightResult {
  final List<_HighlightNode> nodes;

  _HighlightResult(this.nodes);

  String get source => nodes.map((e) => e.value).join();
}

class _HighlightNode {

  final String? className;
  final String value;

  const _HighlightNode(this.value, [this.className]);
}

class _HighlightLineRenderer implements HighlightRenderer {

  final List<_HighlightResult> lineResults;
  final List<String?> classNames;
  _HighlightLineRenderer(): lineResults = [
    _HighlightResult([])
  ], classNames = [];

  @override
  void addText(String text) {
    final String? className = classNames.isEmpty ? null : classNames.last;
    final List<String> lines = text.split(TextLineBreak.lf.value);
    lineResults.last.nodes.add(_HighlightNode(lines.first, className));
    if (lines.length > 1) {
      for (int i = 1; i < lines.length; i++) {
        lineResults.add(_HighlightResult([_HighlightNode(lines[i], className)]));
      }
    }
  }

  @override
  void openNode(DataNode node) {
    final String? className = classNames.isEmpty ? null : classNames.last;
    String? newClassName;
    if (className == null || node.scope == null) {
      newClassName = node.scope;
    } else {
      newClassName = '$className-${node.scope!}';
    }
    newClassName = newClassName?.split('.')[0];
    classNames.add(newClassName);
  }


  @override
  void closeNode(DataNode node) {
    if (classNames.isNotEmpty) {
      classNames.removeLast();
    }
  }

}

