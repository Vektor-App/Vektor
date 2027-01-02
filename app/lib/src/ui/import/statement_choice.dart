import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../local/account.dart';
import '../../local/imported_file.dart';
import '../../local/time_zone.dart';
import '../../local/user_data.dart';
import '../../parse/statement_text.dart';
import '../app_card.dart';
import '../card_columns.dart';
import '../day_text.dart';
import '../entry.dart';
import '../labeled_field.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import '../whole_words.dart';

/// The first step of an import: the account and the file.
class StatementChoice extends StatelessWidget {
  const StatementChoice({
    required this.data,
    required this.timeZone,
    required this.accounts,
    required this.usualAccount,
    required this.accountId,
    required this.refusal,
    required this.isOffline,
    required this.onAccount,
    required this.onChoose,
    super.key,
  });

  final UserData data;

  /// Of the user.
  final String timeZone;

  /// The active ones. Null until they are read.
  final List<Account>? accounts;

  /// The one to start with.
  final Future<Account?> usualAccount;

  /// The one that the user has chosen.
  final String? accountId;

  /// Why nothing could be done with a file.
  final Widget? refusal;
  final bool isOffline;
  final ValueChanged<String?> onAccount;

  /// With the id of the account.
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;

    return FutureBuilder(
      future: usualAccount,
      builder: (context, usual) {
        final selected = accountId ?? usual.data?.id;
        final account = accounts
            ?.where((account) => account.id == selected)
            .firstOrNull;
        final loaded = usual.connectionState == ConnectionState.done
            ? accounts
            : null;

        return ScreenLayout(
          header: BackHeader(title: texts.statementTitle),
          actions: [
            if (loaded != null && account == null)
              ButtonNote(
                loaded.isEmpty
                    ? texts.templateImportNoAccounts
                    : texts.templateImportAccountMissing,
              ),
            MainButton(
              label: texts.statementChooseFile,
              onPressed: loaded == null || account == null || isOffline
                  ? null
                  : () => onChoose(account.id),
            ),
          ],
          children: [
            ?refusal,
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpace.betweenFields,
                children: [
                  WholeWords(
                    texts.statementChoose,
                    style: textTheme.titleLarge!,
                  ),
                  AtMost.of(Text(texts.statementFormats)),
                  if (loaded != null && loaded.isNotEmpty)
                    LabeledField.choice(
                      label: texts.statementAccount,
                      value: account?.name ?? texts.choose,
                      onTap: loaded.length == 1 && account != null
                          ? null
                          : () => onAccount(account?.id),
                    ),
                ],
              ),
            ),
            WarningBlock(
              tone: Tone.info,
              title: texts.statementPrivacy,
              text: texts.statementPrivacyText,
            ),
            StreamBuilder(
              stream: data.imports,
              builder: (_, imports) => _Before(
                imports: imports.data ?? const [],
                today: dayOf(inTimeZone(data.now(), timeZone)),
                timeZone: timeZone,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The last files that were imported.
class _Before extends StatelessWidget {
  const _Before({
    required this.imports,
    required this.today,
    required this.timeZone,
  });

  static const _max = 5;

  final List<ImportedFile> imports;
  final LocalDate today;
  final String timeZone;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);
    if (imports.isEmpty) return const SizedBox.shrink();

    return AppCard(
      hasRows: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpace.inline,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppCard.rowPadding),
            child: Semantics(
              header: true,
              child: WholeWords(
                texts.statementBefore,
                style: Theme.of(context).textTheme.titleMedium!,
              ),
            ),
          ),
          for (final file in imports.take(_max))
            Entry(
              // One that an earlier version has sent can have line breaks.
              title: oneLine(file.fileName),
              text: texts.statementLines(
                dayText(
                  context,
                  dayOf(inTimeZone(file.importedAt, timeZone)),
                  today: today,
                ),
                file.lineCount,
              ),
              onTap: null,
            ),
        ],
      ),
    );
  }
}
