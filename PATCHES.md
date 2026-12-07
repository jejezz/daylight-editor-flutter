# re_editor 0.10.0 포크(daylight-editor-flutter)의 고친 점

- 글꼴 기능(OpenType feature)을 줄 수 있게 했다. 원본의 `CodeEditorStyle`에는 `fontFeatures`가 없어서 합자(ligature)를 끌 수 없었다.
  - `lib/src/code_editor.dart`: `CodeEditorStyle.fontFeatures`를 더하고, 편집기 본문 글꼴(`baseStyle`)에 넘긴다.
  - 구문 강조 조각은 이 글꼴을 이어받는다(엔진이 안 정한 값은 부모 것을 쓴다).
- 세로 블록(사각형) 선택: Alt(Option)+드래그. 원본은 선택이 연속된 한 구간뿐이다.
  - `code_line.dart`: `CodeBlockSelection`(줄 범위 + 열 범위)과 `CodeLineEditingController.blockSelection`을 더한다. 선택·글이 바뀌면 지워진다.
  - `_code_selection.dart`: Alt를 누르고 눌렀을 때 시작점을 기억해 드래그하면 `blockSelection`을 정한다.
  - `_code_field.dart`: `_CodeFieldBlockSelectionPainter`가 줄마다 같은 열 범위를 칠한다. `_code_line.dart`: `copy()`는 블록이 있으면 줄마다 잘라 줄바꿈으로 잇는다.
  - 열은 글자 위치(offset)다 — 한글 같은 넓은 글자가 섞이면 화면 열과 어긋날 수 있다. 블록이 있으면 `edit`(타이핑)·`deleteBackward/Forward/deleteSelection`·`cut`·`paste`가 블록을 줄마다 처리한다(`_replaceBlockColumns`) — 짧은 줄과 접힌 줄은 건드리지 않고, 처리 뒤에도 폭 0 블록이 남아 계속 이어 칠 수 있다. 입력기(IME, 한글)는 조합 범위를 알려 주지 않는 경우(macOS)가 있어, 커서 줄의 앞뒤 공통 부분을 비교해 바뀐 구간을 찾고 같은 열에 모든 줄을 같이 바꾼다(`edit`) — 'ㅎ'→'하'처럼 앞 글자를 바꾸는 조합도 된다.
- 찾기 결과의 위치 계산을 한 번의 순회로 (0.10.0+2). 원본은 일치마다 첫 줄부터 줄 길이를 더해 위치를 찾아 일치 수 × 줄 수만큼 걸렸다
  (10만 줄·일치 20만 개에서 12.8초). 일치는 앞에서부터 나오므로 줄을 한 번만 따라가며 찾는다(같은 조건에서 1 ms, 결과는 같다).
  - `lib/src/_code_find.dart`: `_findPosition` 대신 `_LinePositions.find`. 줄 끝 위치는 그 줄에 속하고, 문서 끝을 넘으면 offset -1 인 것도 원본과 같다.
  - `test/find_positions_test.dart`: 원본 계산을 시험 안에 두고 결과를 비교한다.
- 편집할 때마다 문서 전체를 다시 세던 것 두 가지를 고쳤다 (0.10.0+3). 10 MB(30만 줄)에서 입력 한 번에 UI 가 30–50 ms 멈췄다.
  - `lib/src/code_lines.dart`·`_code_lines.dart`: 줄 조각(256줄)은 줄 수를 캐시하는데, 편집마다 다른 모든 조각을 `copyWith(dirty: true)` 로 복사하면서
    줄 수를 처음부터 다시 셌다. 같은 줄 목록이면 캐시한 줄 수를 넘긴다. `add`·`[]=` 도 바뀐 줄만 더하고 뺀다.
  - `lib/src/code_chunk.dart`: 접기를 쓰지 않을 때(`NonCodeChunkAnalyzer`)도 편집마다 문서 전체를 isolate 로 복사해 보냈다. 보내지 않는다.
  - 시험: `test/line_count_cache_test.dart` (편집·접기·지우기·되돌리기 뒤 줄 수가 다시 센 값과 같음), `test/chunk_noop_test.dart`.
- 찾기에 단어 단위와 바꿀 글 풀이를 더했다 (0.10.0+4). 원본은 대소문자·정규식뿐이고, 바꾸기는 입력한 글을 그대로 넣어 `$1` 을 쓸 수 없었다.
  - `lib/src/code_find.dart`: `CodeFindOption.wholeWord`(기본 식은 `\b(?:…)\b`), `CodeFindController.toggleWholeWord()`,
    `regExpBuilder`(찾을 말 → 정규식, 찾기 isolate 로도 보내므로 최상위·정적 함수), `replacementBuilder`(일치마다 바꿀 글).
    둘 다 없으면 원본과 같다 — 앱이 단어 글자(한글 포함)와 `$1` 규칙을 정한다.
  - `lib/src/_code_find.dart`: 찾기 isolate 에 식 만드는 함수를 넘기고, 하나 바꾸기는 일치를 그 줄에서 다시 맞춰 풀고,
    모두 바꾸기는 `replaceAllMapped` 로 한 번에(실행 취소 한 번).
  - `lib/src/code_line.dart`·`_code_line.dart`: `CodeLineEditingController.replaceAllMapped`. `replaceAll` 은 같은 구현에 고정 글을 넘긴다.
  - 시험: `test/find_options_test.dart`.
- 선택 영역 안에서 찾기 (0.10.0+5). 원본은 문서 전체만 찾는다.
  - `lib/src/code_find.dart`: `CodeFindOption.range`(접기와 상관없는 줄 번호, `inSelection`), `CodeFindController.toggleInSelection()` — 켤 때의 선택을 범위로 둔다. 빈 선택이면 켜지지 않는다.
  - `lib/src/_code_find.dart`: 찾기 isolate 가 범위 밖 일치를 뺀다. 모두 바꾸기는 범위 안 일치만 한 번에 바꾸고, 하나 바꾸기와 함께 범위 끝을 바뀐 길이만큼 옮긴다(글 위치로 바꿔 계산).
    직접 입력한 편집은 범위를 옮기지 않는다.
  - 시험: `test/find_in_selection_test.dart`.
- 탭 들여쓰기 (0.10.0+6). 원본은 들여쓰기가 언제나 공백이고 앞 공백을 셀 때 탭을 세지 않아, 탭으로 들여 쓴 파일에서 Enter 를 치면 들여쓰기가 사라졌다.
  - `lib/src/code_line.dart`: `CodeLineOptions.useTabs`(`indent` 가 탭 하나), `CodeLineEditingController.options` setter.
  - `lib/src/_code_line.dart`: 앞 공백을 셀 때 탭도 센다(Enter 의 들여쓰기 맞춤, 똑똑한 Home, 지우기). 들여쓰기·내어쓰기는 탭 모드에서 탭 하나를 더하고 뺀다.
    공백 모드의 내어쓰기는 줄 앞의 탭을 통째로 지운다 (탭을 공백처럼 잘라 내지 않는다).
  - 시험: `test/indent_tabs_test.dart`.
- 오른쪽 클릭이 선택을 풀지 않게 (0.10.0+8). 원본은 포인터를 누를 때 단추를 가리지 않아, 오른쪽 클릭도 커서를 옮기고 선택을 풀었다 — 오른쪽 클릭 메뉴가 고른 글을 다룰 수 없었다.
  - `lib/src/_code_selection.dart`: `_onSecondaryPointerDown` — 선택 안을 누르면 그대로 두고, 밖이면 커서만 옮긴다. 블록 선택은 남긴다.
  - 시험: `test/secondary_click_test.dart`.
- 원본이 고치면 되돌린다.
