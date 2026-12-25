import 'package:material_ui/material_ui.dart';
import 'package:vektor_core/vektor_core.dart';

import '../../../l10n/app_localizations.dart';
import '../../parse/own_words.dart';
import '../../parse/template_preview.dart';
import '../app_card.dart';
import '../choice_screen.dart';
import '../screen_layout.dart';
import '../theme.dart';
import '../tone.dart';
import '../warning_block.dart';
import 'name_screen.dart';
import 'shop_mark_screen.dart';

/// Asks what a word of a bank means. Closes with the [template] that knows it.
class WordScreen extends StatelessWidget {
  const WordScreen({
    required this.word,
    required this.template,
    required this.isSignMissing,
    required this.shop,
    required this.onName,
    super.key,
  });

  final String word;
  final NotificationTemplate template;

  /// The word is known, but nothing says whether it is an expense.
  final bool isSignMissing;

  /// When the word can be a part of it.
  final ShopMark? shop;

  /// It is a name that the app cannot find a shop in the place of.
  final VoidCallback onName;

  @override
  Widget build(BuildContext context) {
    final texts = AppLocalizations.of(context);

    /// A word that is not in the marked place does not become readable with it.
    Future<void> handleName() async {
      final navigator = Navigator.of(context);
      final mark = shop?.name.contains(word) ?? false ? shop : null;

      if (mark == null) {
        final isSeen = await navigator.push(
          MaterialPageRoute<bool>(builder: (_) => NameScreen(name: word)),
        );
        if (isSeen == true && navigator.mounted) {
          onName();
          navigator.pop();
        }

        return;
      }

      final marked = await navigator.push(
        MaterialPageRoute<NotificationTemplate>(
          builder: (_) => ShopMarkScreen(mark: mark),
        ),
      );

      if (marked != null && navigator.mounted) navigator.pop(marked);
    }

    return ScreenLayout(
      header: BackHeader(title: texts.wordTitle(word)),
      children: [
        WarningBlock(
          tone: Tone.warn,
          title: texts.wordNotName,
          text: texts.wordNotNameText,
        ),
        AppCard(
          hasRows: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpace.inline,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppCard.rowPadding,
                ),
                child: Text(texts.wordAlways),
              ),
              ChoiceOption(
                label: texts.wordName,
                note: null,
                isSelected: false,
                onTap: handleName,
              ),
              for (final meaning in WordMeaning.values)
                if (!isSignMissing || meaning != WordMeaning.nothing)
                  ChoiceOption(
                    label: meaningText(texts, meaning),
                    note: null,
                    isSelected: false,
                    onTap: () =>
                        Navigator.of(context)
                            .pop(OwnWords.add(template, word, meaning)),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

String meaningText(AppLocalizations texts, WordMeaning meaning) =>
    switch (meaning) {
      WordMeaning.expense => texts.wordExpense,
      WordMeaning.income => texts.wordIncome,
      WordMeaning.nothing => texts.wordNothing,
    };
