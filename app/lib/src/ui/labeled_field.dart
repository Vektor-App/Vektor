import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

/// A label, a field, and a hint or an error under it.
class LabeledField extends StatelessWidget {
  /// A field to type in.
  const LabeledField({
    required this.label,
    required TextEditingController this.controller,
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
  Widget build(BuildContext context) {
    final ThemeData(:colorScheme, :textTheme) = Theme.of(context);
    final muted = textTheme.bodySmall?.copyWith(
      color: colorScheme.onSurfaceVariant,
    );
    // The border shows the error, the text is drawn below like the hint.
    final decoration = InputDecoration(
      hintText: placeholder,
      error: error == null ? null : const SizedBox.shrink(),
    );
    final value = this.value;

    // One node for a screen reader, so the field has its name.
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text(label, style: muted),
          if (value == null)
            TextField(
              controller: controller,
              decoration: decoration,
              style: textTheme.bodyLarge,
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
            Semantics(
              button: onTap != null,
              child: Material(
                color: Theme.of(context).inputDecorationTheme.fillColor,
                borderRadius: const BorderRadius.all(AppRadius.inner),
                child: InkWell(
                  onTap: onTap,
                  borderRadius: const BorderRadius.all(AppRadius.inner),
                  child: InputDecorator(
                    // Its own fill would cover the highlight.
                    decoration: decoration.copyWith(filled: false),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(value, style: textTheme.bodyLarge),
                        ),
                        if (onTap != null)
                          const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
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
    );
  }
}
