import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'card_columns.dart';
import 'control.dart';
import 'seen_whole.dart';
import 'theme.dart';
import 'whole_words.dart';

/// A label, a field, and a hint or an error under it.
class LabeledField extends StatelessWidget {
  /// A field to type in.
  const LabeledField({
    required this.label,
    required TextEditingController this.controller,
    this.focusNode,
    this.hint,
    this.error,
    this.placeholder,
    this.obscureText = false,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.textInputAction,
    this.autofillHints,
    this.isVerbatim = false,
    super.key,
  }) : value = null,
       onTap = null;

  /// The [value] is chosen from a list that [onTap] opens. Null: it cannot be
  /// changed.
  const LabeledField.choice({
    required this.label,
    required String this.value,
    required this.onTap,
    this.hint,
    this.error,
    super.key,
  }) : controller = null,
       focusNode = null,
       placeholder = null,
       obscureText = false,
       maxLines = 1,
       keyboardType = null,
       inputFormatters = null,
       onChanged = null,
       onSubmitted = null,
       textInputAction = null,
       autofillHints = null,
       isVerbatim = false;

  final String label;
  final String? hint;

  /// Takes the place of the [hint].
  final String? error;

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? placeholder;
  final bool obscureText;
  final int maxLines;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputAction? textInputAction;
  final Iterable<String>? autofillHints;

  /// Not words: a login, an address or a password. The keyboard neither corrects
  /// nor remembers it.
  final bool isVerbatim;

  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      AtMost(width: AtMost.field, child: _build(context));

  Widget _build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    final value = this.value;
    final isLocked = Locked.of(context);

    // One node for a screen reader, so the field has its name.
    return SeenWhole(
      hasMessage: error != null,
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(label, style: muted),
            if (value == null)
              TextField(
                controller: controller,
                focusNode: focusNode,
                enabled: !isLocked,
                // The border shows the error, the text is drawn below like the
                // hint.
                decoration: InputDecoration(
                  hintText: placeholder,
                  error: error == null ? null : const SizedBox.shrink(),
                ),
                style: textTheme.bodyLarge?.copyWith(
                  color: isLocked ? colorScheme.onSurfaceVariant : null,
                ),
                obscureText: obscureText,
                maxLines: maxLines,
                keyboardType: keyboardType,
                inputFormatters: inputFormatters,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                textInputAction: textInputAction,
                autofillHints: autofillHints,
                autocorrect: !isVerbatim,
                enableSuggestions: !isVerbatim,
              )
            else
              Control(
                onTap: onTap,
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 14,
                ),
                style: fieldStyle(Theme.of(context), hasError: error != null),
                child: Row(
                  children: [
                    Expanded(
                      child: Builder(
                        builder: (context) => WholeWords(
                          value,
                          style: DefaultTextStyle.of(context).style,
                        ),
                      ),
                    ),
                    if (onTap != null) const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ),
            if (error case final error?)
              Text(
                error,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
              )
            else if (hint case final hint?)
              Text(hint, style: muted),
          ],
        ),
      ),
    );
  }
}
