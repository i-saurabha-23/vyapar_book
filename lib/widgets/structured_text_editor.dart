import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum _StructuredTransform { bold, italic, underline }

enum _EditorAction { bullet, numbered, dashed, indent, outdent }

class StructuredTextEditor extends StatefulWidget {
  const StructuredTextEditor({
    required this.controller,
    required this.labelText,
    super.key,
    this.hintText,
    this.minLines = 4,
    this.maxLines = 8,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final int minLines;
  final int maxLines;
  final bool enabled;

  @override
  State<StructuredTextEditor> createState() => _StructuredTextEditorState();
}

class _StructuredTextEditorState extends State<StructuredTextEditor> {
  final FocusNode _editorFocusNode = FocusNode();

  @override
  void dispose() {
    _editorFocusNode.dispose();
    super.dispose();
  }

  void _runMutation(VoidCallback mutation) {
    if (!widget.enabled) return;
    mutation();
    _editorFocusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(KeyEvent event) {
    if (!widget.enabled) return KeyEventResult.ignored;
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final keyboard = HardwareKeyboard.instance;
    final ctrlOrMeta = keyboard.isControlPressed || keyboard.isMetaPressed;

    if (ctrlOrMeta && key == LogicalKeyboardKey.keyB) {
      _runMutation(
        () => _applyTransform(widget.controller, _StructuredTransform.bold),
      );
      return KeyEventResult.handled;
    }
    if (ctrlOrMeta && key == LogicalKeyboardKey.keyI) {
      _runMutation(
        () => _applyTransform(widget.controller, _StructuredTransform.italic),
      );
      return KeyEventResult.handled;
    }
    if (ctrlOrMeta && key == LogicalKeyboardKey.keyU) {
      _runMutation(
        () => _applyTransform(widget.controller, _StructuredTransform.underline),
      );
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.tab) {
      _runMutation(
        () => _applyList(
          widget.controller,
          keyboard.isShiftPressed ? _EditorAction.outdent : _EditorAction.indent,
        ),
      );
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      _runMutation(() => _continueListOnEnter(widget.controller));
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            _toolButton(
              icon: Icons.format_bold,
              tooltip: 'Bold (Ctrl+B)',
              onPressed: () => _runMutation(
                () => _applyTransform(widget.controller, _StructuredTransform.bold),
              ),
            ),
            _toolButton(
              icon: Icons.format_italic,
              tooltip: 'Italic (Ctrl+I)',
              onPressed: () => _runMutation(
                () =>
                    _applyTransform(widget.controller, _StructuredTransform.italic),
              ),
            ),
            _toolButton(
              icon: Icons.format_underlined,
              tooltip: 'Underline (Ctrl+U)',
              onPressed: () => _runMutation(
                () => _applyTransform(
                  widget.controller,
                  _StructuredTransform.underline,
                ),
              ),
            ),
            _toolButton(
              icon: Icons.format_list_bulleted,
              tooltip: 'Bullet List',
              onPressed: () =>
                  _runMutation(() => _applyList(widget.controller, _EditorAction.bullet)),
            ),
            _toolButton(
              icon: Icons.format_list_numbered,
              tooltip: 'Numbered List',
              onPressed: () => _runMutation(
                () => _applyList(widget.controller, _EditorAction.numbered),
              ),
            ),
            _toolButton(
              icon: Icons.horizontal_rule,
              tooltip: 'Dashed List',
              onPressed: () =>
                  _runMutation(() => _applyList(widget.controller, _EditorAction.dashed)),
            ),
            _toolButton(
              icon: Icons.format_indent_increase,
              tooltip: 'Indent (Tab)',
              onPressed: () =>
                  _runMutation(() => _applyList(widget.controller, _EditorAction.indent)),
            ),
            _toolButton(
              icon: Icons.format_indent_decrease,
              tooltip: 'Outdent (Shift+Tab)',
              onPressed: () => _runMutation(
                () => _applyList(widget.controller, _EditorAction.outdent),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Focus(
          onKeyEvent: (node, event) => _handleKeyEvent(event),
          child: TextFormField(
            focusNode: _editorFocusNode,
            controller: widget.controller,
            enabled: widget.enabled,
            minLines: widget.minLines,
            maxLines: widget.maxLines,
            keyboardType: TextInputType.multiline,
            textInputAction: TextInputAction.newline,
            decoration: InputDecoration(
              labelText: widget.labelText,
              hintText: widget.hintText,
              helperText:
                  'Ctrl+B/I/U, bullet/numbered/dashed lists, Enter continues list, Tab for indent.',
            ),
          ),
        ),
      ],
    );
  }

  Widget _toolButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: 36,
      height: 36,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        tooltip: tooltip,
        splashRadius: 18,
      ),
    );
  }
}

void _applyTransform(
  TextEditingController controller,
  _StructuredTransform transform,
) {
  final value = controller.value;
  final selection = value.selection;

  if (!selection.isValid || selection.isCollapsed) {
    return;
  }

  final start = selection.start;
  final end = selection.end;
  if (start < 0 || end <= start || end > value.text.length) {
    return;
  }

  final selectedText = value.text.substring(start, end);
  final transformed = _transformText(selectedText, transform);
  if (transformed == selectedText) {
    return;
  }

  final updatedText = value.text.replaceRange(start, end, transformed);
  controller.value = TextEditingValue(
    text: updatedText,
    selection: TextSelection(
      baseOffset: start,
      extentOffset: start + transformed.length,
    ),
  );
}

String _transformText(String input, _StructuredTransform transform) {
  switch (transform) {
    case _StructuredTransform.bold:
      return input.split('').map(_toBoldUnicode).join();
    case _StructuredTransform.italic:
      return input.split('').map(_toItalicUnicode).join();
    case _StructuredTransform.underline:
      return input.split('').map(_toUnderlineUnicode).join();
  }
}

String _toBoldUnicode(String char) {
  final code = char.codeUnitAt(0);
  if (_isUppercaseLetter(code)) {
    return String.fromCharCode(0x1D400 + (code - 0x41));
  }
  if (_isLowercaseLetter(code)) {
    return String.fromCharCode(0x1D41A + (code - 0x61));
  }
  if (_isDigit(code)) {
    return String.fromCharCode(0x1D7CE + (code - 0x30));
  }
  return char;
}

String _toItalicUnicode(String char) {
  final code = char.codeUnitAt(0);
  if (_isUppercaseLetter(code)) {
    return String.fromCharCode(0x1D434 + (code - 0x41));
  }
  if (_isLowercaseLetter(code)) {
    return String.fromCharCode(0x1D44E + (code - 0x61));
  }
  return char;
}

String _toUnderlineUnicode(String char) {
  if (char.trim().isEmpty) {
    return char;
  }
  return '$char\u0332';
}

bool _isUppercaseLetter(int code) => code >= 0x41 && code <= 0x5A;

bool _isLowercaseLetter(int code) => code >= 0x61 && code <= 0x7A;

bool _isDigit(int code) => code >= 0x30 && code <= 0x39;

void _applyList(TextEditingController controller, _EditorAction action) {
  final value = controller.value;
  final selection = value.selection;
  final text = value.text;

  if (!selection.isValid) {
    return;
  }

  final start = math.max(0, selection.start);
  final end = math.max(0, selection.end);

  if (selection.isCollapsed && action == _EditorAction.indent) {
    final updatedText = text.replaceRange(start, end, '\t');
    controller.value = value.copyWith(
      text: updatedText,
      selection: TextSelection.collapsed(offset: start + 1),
    );
    return;
  }

  if (selection.isCollapsed && action == _EditorAction.outdent) {
    if (start > 0 && text[start - 1] == '\t') {
      final updatedText = text.replaceRange(start - 1, start, '');
      controller.value = value.copyWith(
        text: updatedText,
        selection: TextSelection.collapsed(offset: start - 1),
      );
      return;
    }
    _replaceCurrentLine(controller, _removeOneIndent);
    return;
  }

  if (selection.isCollapsed) {
    _replaceCurrentLine(
      controller,
      (line) {
        switch (action) {
          case _EditorAction.bullet:
            return _applyListMarker(line, marker: '\u2022 ');
          case _EditorAction.numbered:
            return _applyListMarker(line, marker: '1. ');
          case _EditorAction.dashed:
            return _applyListMarker(line, marker: '- ');
          case _EditorAction.indent:
            return '\t$line';
          case _EditorAction.outdent:
            return _removeOneIndent(line);
        }
      },
    );
    return;
  }

  _replaceSelectedLines(controller, (line, index) {
    switch (action) {
      case _EditorAction.bullet:
        return _applyListMarker(line, marker: '\u2022 ');
      case _EditorAction.numbered:
        return _applyListMarker(line, marker: '${index + 1}. ');
      case _EditorAction.dashed:
        return _applyListMarker(line, marker: '- ');
      case _EditorAction.indent:
        return '\t$line';
      case _EditorAction.outdent:
        return _removeOneIndent(line);
    }
  });
}

void _continueListOnEnter(TextEditingController controller) {
  final value = controller.value;
  final selection = value.selection;
  final text = value.text;

  if (!selection.isValid) {
    return;
  }

  var start = selection.start;
  var end = selection.end;

  if (start > end) {
    final temp = start;
    start = end;
    end = temp;
  }

  start = start.clamp(0, text.length);
  end = end.clamp(0, text.length);

  if (!selection.isCollapsed) {
    final updated = text.replaceRange(start, end, '\n');
    controller.value = value.copyWith(
      text: updated,
      selection: TextSelection.collapsed(offset: start + 1),
    );
    return;
  }

  final caret = start;
  final lineStart = caret == 0 ? 0 : text.lastIndexOf('\n', caret - 1) + 1;
  var lineEnd = text.indexOf('\n', caret);
  if (lineEnd == -1) {
    lineEnd = text.length;
  }

  final line = text.substring(lineStart, lineEnd);
  final marker = _extractListMarker(line);

  final continuation = marker == null ? '' : '${marker.indent}${marker.nextMarker}';
  final insertText = '\n$continuation';
  final updated = text.replaceRange(caret, caret, insertText);

  controller.value = value.copyWith(
    text: updated,
    selection: TextSelection.collapsed(offset: caret + insertText.length),
  );
}

void _replaceCurrentLine(
  TextEditingController controller,
  String Function(String line) mapper,
) {
  final value = controller.value;
  final selection = value.selection;
  final text = value.text;

  if (!selection.isValid) {
    return;
  }

  final caret = selection.extentOffset.clamp(0, text.length);
  final lineStart = caret == 0 ? 0 : text.lastIndexOf('\n', caret - 1) + 1;
  var lineEnd = text.indexOf('\n', caret);
  if (lineEnd == -1) {
    lineEnd = text.length;
  }

  final line = text.substring(lineStart, lineEnd);
  final replaced = mapper(line);
  final updated = text.replaceRange(lineStart, lineEnd, replaced);

  controller.value = value.copyWith(
    text: updated,
    selection: TextSelection.collapsed(offset: lineStart + replaced.length),
  );
}

String _applyListMarker(String line, {required String marker}) {
  final tabs = _leadingTabs(line);
  final textWithoutTabs = line.substring(tabs.length);
  final coreText = _removeListMarker(textWithoutTabs);
  return '$tabs$marker$coreText';
}

String _leadingTabs(String line) {
  return RegExp(r'^\t*').stringMatch(line) ?? '';
}

String _removeListMarker(String content) {
  if (content.startsWith('\u2022 ')) {
    return content.substring(2);
  }
  if (content.startsWith('- ')) {
    return content.substring(2);
  }
  final numbered = RegExp(r'^\d+\.\s+').firstMatch(content);
  if (numbered != null) {
    return content.substring(numbered.end);
  }
  return content;
}

String _removeOneIndent(String line) {
  if (line.startsWith('\t')) {
    return line.substring(1);
  }
  if (line.startsWith('  ')) {
    return line.substring(2);
  }
  return line;
}

void _replaceSelectedLines(
  TextEditingController controller,
  String Function(String line, int index) mapper,
) {
  final value = controller.value;
  final text = value.text;
  final selection = value.selection;

  if (!selection.isValid) {
    return;
  }

  var start = selection.start;
  var end = selection.end;

  if (start > end) {
    final temp = start;
    start = end;
    end = temp;
  }

  start = start.clamp(0, text.length);
  end = end.clamp(0, text.length);

  final lineStart = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
  var lineEnd = text.indexOf('\n', end);
  if (lineEnd == -1) {
    lineEnd = text.length;
  }

  final selectedBlock = text.substring(lineStart, lineEnd);
  final lines = selectedBlock.split('\n');
  final replacedLines = <String>[];

  for (var i = 0; i < lines.length; i++) {
    replacedLines.add(mapper(lines[i], i));
  }

  final replacedBlock = replacedLines.join('\n');
  final updatedText = text.replaceRange(lineStart, lineEnd, replacedBlock);

  controller.value = value.copyWith(
    text: updatedText,
    selection: TextSelection.collapsed(offset: lineStart + replacedBlock.length),
  );
}

class _ListMarkerInfo {
  const _ListMarkerInfo({required this.indent, required this.nextMarker});

  final String indent;
  final String nextMarker;
}

_ListMarkerInfo? _extractListMarker(String line) {
  final bullet = RegExp(r'^([ \t]*)\u2022\s+').firstMatch(line);
  if (bullet != null) {
    return _ListMarkerInfo(indent: bullet.group(1) ?? '', nextMarker: '\u2022 ');
  }

  final dashed = RegExp(r'^([ \t]*)-\s+').firstMatch(line);
  if (dashed != null) {
    return _ListMarkerInfo(indent: dashed.group(1) ?? '', nextMarker: '- ');
  }

  final numbered = RegExp(r'^([ \t]*)(\d+)\.\s+').firstMatch(line);
  if (numbered != null) {
    final current = int.tryParse(numbered.group(2) ?? '1') ?? 1;
    return _ListMarkerInfo(
      indent: numbered.group(1) ?? '',
      nextMarker: '${current + 1}. ',
    );
  }

  return null;
}
