import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../labeled_field.dart';

/// Why the plan changes: every change says it (UC-10).
class ReasonField extends StatelessWidget {
  const ReasonField({
    required this.controller,
    required this.error,
    required this.onChanged,
    super.key,
  });

  final TextEditingController controller;
  final String? error;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) => LabeledField(
    label: AppLocalizations.of(context).planReason,
    controller: controller,
    error: error,
    maxLines: 3,
    onChanged: (_) => onChanged(),
  );
}
