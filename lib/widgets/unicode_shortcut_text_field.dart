import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

enum UnicodeTextTransform { bold, italic, underline }

class _UnicodeTransformIntent extends Intent {
  const _UnicodeTransformIntent(this.transform);

  final UnicodeTextTransform transform;
}

class UnicodeShortcutTextField extends StatelessWidget {
  const UnicodeShortcutTextField({
    required this.controller,
    super.key,
    this.labelText,
    this.hintText,
    this.maxLines = 1,
    this.validator,
    this.onChanged,
    this.enabled = true,
    this.showShortcutHint = true,
  });

  final TextEditingController controller;
  final String? labelText;
  final String? hintText;
  final int maxLines;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool showShortcutHint;

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.keyB, control: true):
            _UnicodeTransformIntent(UnicodeTextTransform.bold),
        SingleActivator(LogicalKeyboardKey.keyI, control: true):
            _UnicodeTransformIntent(UnicodeTextTransform.italic),
        SingleActivator(LogicalKeyboardKey.keyU, control: true):
            _UnicodeTransformIntent(UnicodeTextTransform.underline),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _UnicodeTransformIntent: CallbackAction<_UnicodeTransformIntent>(
            onInvoke: (intent) {
              _applyUnicodeTransform(
                controller: controller,
                transform: intent.transform,
              );
              return null;
            },
          ),
        },
        child: TextFormField(
          controller: controller,
          enabled: enabled,
          maxLines: maxLines,
          validator: validator,
          onChanged: onChanged,
          decoration: InputDecoration(
            labelText: labelText,
            hintText: hintText,
            helperText: showShortcutHint
                ? 'Shortcuts: Ctrl+B, Ctrl+I, Ctrl+U'
                : null,
          ),
        ),
      ),
    );
  }
}

void _applyUnicodeTransform({
  required TextEditingController controller,
  required UnicodeTextTransform transform,
}) {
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

String _transformText(String input, UnicodeTextTransform transform) {
  switch (transform) {
    case UnicodeTextTransform.bold:
      return input.split('').map(_toBoldUnicode).join();
    case UnicodeTextTransform.italic:
      return input.split('').map(_toItalicUnicode).join();
    case UnicodeTextTransform.underline:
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
