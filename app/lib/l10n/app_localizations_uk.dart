// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Ukrainian (`uk`).
class AppLocalizationsUk extends AppLocalizations {
  AppLocalizationsUk([String locale = 'uk']) : super(locale);

  @override
  String get appTitle => 'Vektor';

  @override
  String get startErrorTitle => 'Vektor не запускається';

  @override
  String get startErrorText =>
      'Не вдалося відкрити дані на цьому пристрої. Їх не видалено. Спробуйте відкрити Vektor ще раз.';

  @override
  String get startErrorNoStorage =>
      'Цей браузер не дає Vektor зберігати дані. У деяких браузерах так працює приватне вікно. Відкрийте Vektor у звичайному вікні або в іншому браузері.';

  @override
  String get startErrorSignOut => 'Вийти й видалити дані';

  @override
  String get tryAgain => 'Повторити';

  @override
  String tryAgainOther(String action) {
    return 'Ще раз надішле «$action».';
  }

  @override
  String get back => 'Назад';

  @override
  String get signInSubtitle => 'Дорога від виплати до виплати';

  @override
  String get signInAddress => 'Адреса сервера';

  @override
  String get signInLogin => 'Логін';

  @override
  String get signInPassword => 'Пароль';

  @override
  String get addressMissing => 'Введіть адресу сервера.';

  @override
  String get loginMissing => 'Введіть логін.';

  @override
  String get signInAction => 'Увійти';

  @override
  String get signInRunning => 'Входимо';

  @override
  String get signInNoSignUp =>
      'Тут немає реєстрації: обліковий запис створює адміністратор сервера.';

  @override
  String get signInWrong => 'Неправильний логін або пароль';

  @override
  String signInSuspended(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Вхід призупинено до $timeString';
  }

  @override
  String get signInSuspendedText => 'Було 5 невдалих спроб поспіль.';

  @override
  String get signInTemporaryExpired =>
      'Термін дії тимчасового пароля минув, зверніться до адміністратора';

  @override
  String get addressInvalid => 'Це не адреса сервера.';

  @override
  String get addressNotHttps => 'Адреса має починатися з https://';

  @override
  String get addressNotOnlyServer =>
      'Потрібен лише сервер, без шляху й логіна.';

  @override
  String get passwordEmpty => 'Введіть пароль.';

  @override
  String get serverUnavailable => 'Сервер недоступний';

  @override
  String get serverUnavailableText => 'Перевірте адресу та з’єднання.';

  @override
  String get serverUnavailableShort => 'Перевірте з’єднання.';

  @override
  String get serverBusy => 'Сервер зайнятий, спробуйте пізніше';

  @override
  String get serverBusyText => 'Цю спробу не зараховано.';

  @override
  String get connectionNeeded => 'Потрібне з’єднання із сервером';

  @override
  String get requestRefused => 'Сервер відхилив запит';

  @override
  String get newPasswordForcedTitle => 'Задайте свій пароль';

  @override
  String get newPasswordForcedSubtitle => 'Ви увійшли з тимчасовим паролем';

  @override
  String get newPasswordTitle => 'Змінити пароль';

  @override
  String get newPasswordTemporary => 'Тимчасовий пароль';

  @override
  String get newPasswordCurrent => 'Поточний пароль';

  @override
  String get newPasswordNew => 'Новий пароль';

  @override
  String get newPasswordRepeat => 'Повторіть його';

  @override
  String get newPasswordForcedHint =>
      'Щонайменше 10 символів, не логін і не тимчасовий пароль.';

  @override
  String get newPasswordHint =>
      'Щонайменше 10 символів, не збігається з логіном.';

  @override
  String get newPasswordFirst => 'Спочатку змініть пароль';

  @override
  String get newPasswordFirstText => 'Усе інше відкриється після цього.';

  @override
  String get newPasswordForcedAction => 'Зберегти й продовжити';

  @override
  String get newPasswordRunning => 'Зберігаємо';

  @override
  String newPasswordTooShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count символу',
      many: '$count символів',
      few: '$count символи',
      one: '$count символ',
    );
    return 'Закороткий: $_temp0, потрібно щонайменше 10.';
  }

  @override
  String get newPasswordTooLong => 'Задовгий: не більше ніж 1000 символів.';

  @override
  String get newPasswordSameAsLogin => 'Пароль не може збігатися з логіном.';

  @override
  String get newPasswordSameAsTemporary =>
      'Це тимчасовий пароль. Виберіть інший.';

  @override
  String get newPasswordNotRepeated => 'Паролі не збігаються.';

  @override
  String get newPasswordWrong => 'Неправильний пароль. Пароль не змінено.';

  @override
  String get newPasswordDone => 'Пароль змінено';

  @override
  String newPasswordSuspended(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Недоступно до $timeString';
  }

  @override
  String get newPasswordSuspendedText => 'Було 5 неправильних паролів поспіль.';

  @override
  String get feed => 'Стрічка';

  @override
  String get review => 'Розбір';

  @override
  String get plan => 'План';

  @override
  String get savings => 'Скарбнички';

  @override
  String get more => 'Ще';

  @override
  String get devices => 'Пристрої';

  @override
  String devicesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count пристрою',
      many: '$count пристроїв',
      few: '$count пристрої',
      one: '$count пристрій',
    );
    return '$_temp0';
  }

  @override
  String get devicesSubtitle => 'Де ви увійшли';

  @override
  String get devicesThis => 'цей пристрій';

  @override
  String get devicesNow => 'зараз';

  @override
  String get devicesLoading => 'Завантажуємо дані';

  @override
  String devicesLastSeen(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.MMMd(localeName);
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return '$dateString, $timeString';
  }

  @override
  String devicesLastSeenYear(DateTime date, DateTime time) {
    final intl.DateFormat dateDateFormat = intl.DateFormat.yMMMd(localeName);
    final String dateString = dateDateFormat.format(date);
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return '$dateString, $timeString';
  }

  @override
  String get devicesEnd => 'Завершити';

  @override
  String get endDeviceTitle => 'Завершити сеанс?';

  @override
  String get endDeviceText =>
      'На цьому пристрої доведеться увійти знову. Його ненадіслані записи буде видалено.';

  @override
  String get endDeviceAction => 'Завершити сеанс';

  @override
  String get endDeviceRunning => 'Завершуємо сеанс';

  @override
  String get endDeviceKeep => 'Залишити';

  @override
  String get endDevicePartly => 'Завершено не всі сеанси цього пристрою';

  @override
  String endDevicePartlyText(int ended, int count) {
    return 'Завершено $ended з $count. Пристрій ще може бути в системі.';
  }

  @override
  String get signOut => 'Вийти';

  @override
  String get signOutText => 'дані видаляться з цього пристрою';

  @override
  String get signOutTitle => 'Вийти?';

  @override
  String signOutUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Буде втрачено $count ненадісланого запису',
      many: 'Буде втрачено $count ненадісланих записів',
      few: 'Буде втрачено $count ненадіслані записи',
      one: 'Буде втрачено $count ненадісланий запис',
    );
    return '$_temp0';
  }

  @override
  String get signOutUnsentText =>
      'Їх ще немає на сервері. Відкрийте стрічку: там видно, що з ними.';

  @override
  String get signOutUnknown => 'Ненадіслані записи буде втрачено';

  @override
  String get signOutUnknownText =>
      'Дані на цьому пристрої не відкрилися, тому невідомо, скільки їх.';

  @override
  String get signOutAction => 'Вийти і втратити їх';

  @override
  String get signOutStay => 'Залишитися в системі';

  @override
  String get signOutRunning => 'Виходимо';

  @override
  String get signOutRunningText => 'Це може тривати до хвилини.';

  @override
  String get wipeErrorTitle => 'Дані ще на цьому пристрої';

  @override
  String get wipeErrorText =>
      'Їх не вдалося видалити. Повторіть. Якщо не допоможе, запустіть Vektor ще раз.';

  @override
  String get deviceAndroid => 'Телефон Android';

  @override
  String get deviceIos => 'iPhone або iPad';

  @override
  String get deviceMac => 'Mac';

  @override
  String get deviceLinux => 'Комп’ютер з Linux';

  @override
  String get deviceWindows => 'Комп’ютер з Windows';

  @override
  String deviceWeb(String device) {
    return '$device, веб';
  }

  @override
  String get saving => 'Зберігаємо';

  @override
  String get save => 'Зберегти';

  @override
  String get continueAction => 'Продовжити';

  @override
  String get choose => 'Вибрати';

  @override
  String get search => 'Пошук';

  @override
  String get searchNothing => 'Нічого не знайдено';

  @override
  String stepOf(int step, int count) {
    return 'Крок $step з $count';
  }

  @override
  String get setupBasics => 'Почнімо з основного';

  @override
  String get language => 'Мова';

  @override
  String get theme => 'Тема';

  @override
  String get themeNote => 'лише на цьому пристрої';

  @override
  String get themeMode => 'Режим';

  @override
  String get themeSystem => 'Як у системі';

  @override
  String get themeLight => 'Світлий';

  @override
  String get themeDark => 'Темний';

  @override
  String get palette => 'Палітра';

  @override
  String get paletteWarmRoad => 'Тепла дорога';

  @override
  String get paletteSea => 'Море';

  @override
  String get paletteForest => 'Ліс';

  @override
  String get paletteGraphite => 'Графіт';

  @override
  String get iconFollowsTheme => 'Іконка в кольорах теми';

  @override
  String get iconFollowsThemeAndroid =>
      'Іконка змінюється, коли ви виходите із застосунку або блокуєте екран. Застосунок при цьому закривається: усе, що ви не зберегли, зникне. Ярлик на головному екрані може зникнути або переміститися.';

  @override
  String get iconFollowsThemeWeb => 'Змінюється іконка вкладки.';

  @override
  String get mainCurrency => 'Основна валюта';

  @override
  String get mainCurrencyHint =>
      'У ній рахуються план і прогноз. Змінити її можна, лише поки в застосунку ще нічого немає.';

  @override
  String get mainCurrencyFixed => 'вже є рахунок';

  @override
  String get mainCurrencyRefused =>
      'Основну валюту можна змінити, лише поки в застосунку ще нічого немає, тому вона залишається такою, як була.';

  @override
  String get mainCurrencyLocked => 'Її не змінити: вже є рахунок.';

  @override
  String get mainCurrencyMissing => 'Виберіть основну валюту.';

  @override
  String get timeZone => 'Часовий пояс';

  @override
  String get timeZoneOfDevice => 'Як на цьому пристрої';

  @override
  String get timeZoneNote => 'дати закритих періодів не змінюються';

  @override
  String get timeZoneRefused =>
      'Сервер не знає цього часового поясу. Виберіть інший.';

  @override
  String get timeZoneMissing => 'Виберіть часовий пояс.';

  @override
  String get timeZoneSearchHint => 'Англійською, наприклад Europe/Warsaw.';

  @override
  String get setupResumed => 'Минулого разу ви зупинилися тут';

  @override
  String get setupResumedText => 'Усе, що ви ввели, збережено.';

  @override
  String get setupAccounts => 'Ваші рахунки';

  @override
  String get setupAccountsText => 'З тим, що на них зараз.';

  @override
  String get setupThreshold => 'Яка витрата для вас велика?';

  @override
  String get setupThresholdNote => 'Уваги проситимуть лише великі';

  @override
  String get setupThresholdNoteText =>
      'Усе, що менше, вважається повсякденними витратами.';

  @override
  String get setupIncome => 'Коли й скільки?';

  @override
  String get setupIncomeLater => 'Пізніше';

  @override
  String get threshold => 'Велика витрата від';

  @override
  String get thresholdFrom => 'Від цієї суми';

  @override
  String get thresholdMissing => 'Введіть суму, більшу за нуль.';

  @override
  String get amountRefused => 'Сервер не прийняв цю суму.';

  @override
  String get settings => 'Налаштування';

  @override
  String get accounts => 'Рахунки';

  @override
  String get accountsNone => 'Рахунків поки немає';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count рахунку',
      many: '$count рахунків',
      few: '$count рахунки',
      one: '$count рахунок',
    );
    return '$_temp0';
  }

  @override
  String get addAccount => 'Додати рахунок';

  @override
  String get addAccountLater => 'Додати пізніше';

  @override
  String get accountNew => 'Новий рахунок';

  @override
  String get accountBalance => 'На ньому зараз';

  @override
  String get accountBalanceMissing =>
      'Введіть, скільки на ньому зараз, можна 0.';

  @override
  String get accountName => 'Назва';

  @override
  String get accountNameRefused => 'У назві не більше ніж 200 символів.';

  @override
  String get accountNameMissing => 'Введіть назву.';

  @override
  String get accountType => 'Тип';

  @override
  String get accountEveryday => 'Повсякденний';

  @override
  String get accountSavings => 'Ощадний';

  @override
  String get accountsEveryday => 'Повсякденні';

  @override
  String get accountsSavings => 'Ощадні';

  @override
  String get accountEverydayNote => 'повсякденний';

  @override
  String get accountSavingsNote => 'ощадний';

  @override
  String get accountAdd => 'Додати рахунок';

  @override
  String get accountAdding => 'Додаємо';

  @override
  String get accountUnconfirmed =>
      'Можливо, рахунок уже додано. Повторіть, щоб дізнатися: вдруге він не додасться.';

  @override
  String get accountLeaveTitle => 'Закрити форму?';

  @override
  String get accountLeaveWarning => 'Можливо, рахунок уже створено';

  @override
  String get accountLeaveWarningText =>
      'Перевірте список, коли з’явиться з’єднання.';

  @override
  String get accountLeave => 'Закрити';

  @override
  String get accountLeaveStay => 'Залишитися';

  @override
  String deleteAccountNamed(String name) {
    return 'Видалити $name';
  }

  @override
  String get deleteAccountTitle => 'Видалити рахунок?';

  @override
  String get deleteAccountText =>
      'Видалити можна лише рахунок без операцій. Після нього нічого не залишиться.';

  @override
  String get deleteAction => 'Видалити';

  @override
  String get deleteRunning => 'Видаляємо';

  @override
  String get accountHasTransactions => 'На цьому рахунку є операції';

  @override
  String get accountHasTransactionsText =>
      'Його не можна видалити: зникла б історія. В архіві рахунок не враховується, а історія залишається.';

  @override
  String get feedEmpty => 'Ваша стрічка';

  @override
  String get feedNoAccounts => 'Додайте рахунок і поточний залишок';

  @override
  String get feedNoAccountsText =>
      'Стрічка починається з того, що у вас є зараз.';

  @override
  String todayAt(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'сьогодні $timeString';
  }

  @override
  String get balanceNotification => 'сповіщення';

  @override
  String get balanceStatement => 'виписка';

  @override
  String get balanceManual => 'вручну';

  @override
  String balanceHold(String amount) {
    return 'заблоковано $amount';
  }

  @override
  String balancePosted(String amount) {
    return 'проведено $amount';
  }

  @override
  String balanceOld(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count днів',
      few: '$count дні',
      one: '$count день',
    );
    return 'оновлено $_temp0 тому';
  }

  @override
  String get feedOffline => 'немає з’єднання';

  @override
  String feedDataAsOf(String moment) {
    return 'Дані: $moment';
  }

  @override
  String get feedCanSpend => 'Можна витратити';

  @override
  String feedPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String feedInitialPeriod(String from) {
    return 'З $from до першої виплати';
  }

  @override
  String feedBalanceAsOf(String date) {
    return 'За залишком на $date';
  }

  @override
  String feedPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'залишилося $count дня',
      many: 'залишилося $count днів',
      few: 'залишилося $count дні',
      one: 'залишився $count день',
    );
    return 'на день,\n$_temp0';
  }

  @override
  String get feedUntilPayout => 'до виплати';

  @override
  String feedAmountUntilPayout(String amount) {
    return '$amount до виплати';
  }

  @override
  String feedUntilPayoutPerDay(String amount) {
    return 'до виплати, $amount на день';
  }

  @override
  String get feedInAccounts => 'На повсякденних рахунках';

  @override
  String get feedAfterPayments =>
      'На повсякденних рахунках мінус платежі на місяць наперед';

  @override
  String get feedMadeOf => 'З чого складається';

  @override
  String get feedDelayed => 'Виплата затримується';

  @override
  String feedDelayedText(String date, String today) {
    return 'Очікувалася $date, сьогодні $today';
  }

  @override
  String get feedPayoutToday => 'Виплата очікується сьогодні';

  @override
  String get feedInitialNote => 'План почнеться з першої виплати';

  @override
  String get feedInitialNoteText => 'До неї нічого відкладати не потрібно.';

  @override
  String feedReview(int count) {
    return 'Чекають на розбір: $count';
  }

  @override
  String get feedNoIncome => 'Налаштуйте виплати, щоб побачити прогноз';

  @override
  String get feedNoIncomeText =>
      'День виплати й дохід, на який ви чекаєте: звичайний і обережний.';

  @override
  String get feedNotCounted => 'Не вдається порахувати числа';

  @override
  String get feedNotCountedText =>
      'Загальна сума завелика: найімовірніше, на одному з рахунків зайві цифри. Введіть правильний залишок цього рахунку.';

  @override
  String get feedOpenAccounts => 'Відкрити рахунки';

  @override
  String get feedUnreadable => 'Оновіть застосунок';

  @override
  String get feedUnreadableText =>
      'Стрічка надійшла від новішої версії, ця не може її прочитати.';

  @override
  String get feedAdd => 'Додати витрату або дохід';

  @override
  String get feedProvisional => 'Попередньо: ще не все надіслано';

  @override
  String get feedUnsent =>
      'Введене збережено на цьому пристрої, надішлеться пізніше';

  @override
  String get feedUnsentText => 'Після цього числа порахуються заново.';

  @override
  String feedSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Надіслано $count запису',
      many: 'Надіслано $count записів',
      few: 'Надіслано $count записи',
      one: 'Надіслано $count запис',
    );
    return '$_temp0';
  }

  @override
  String feedRefused(String reason) {
    return 'Не надіслано: $reason';
  }

  @override
  String feedRefusedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Не надіслано: $count запису',
      many: 'Не надіслано: $count записів',
      few: 'Не надіслано: $count записи',
      one: 'Не надіслано: $count запис',
    );
    return '$_temp0';
  }

  @override
  String get feedRefusedShow => 'Показати записи';

  @override
  String get feedRefusedHide => 'Сховати записи';

  @override
  String get feedRefusedAccount => 'рахунок видалено або він в архіві';

  @override
  String get feedRefusedAccountText => 'Введіть запис заново з іншим рахунком.';

  @override
  String get feedRefusedFuture => 'цей час ще не настав';

  @override
  String get feedRefusedFutureText =>
      'Перевірте годинник пристрою і введіть запис заново.';

  @override
  String get feedReviewedElsewhere => 'Уже розібрано на іншому пристрої';

  @override
  String get feedReviewedElsewhereText => 'Вводити його заново не потрібно.';

  @override
  String get feedRefusedOther => 'сервер не прийняв запис';

  @override
  String get feedRefusedOtherText => 'Введіть запис заново.';

  @override
  String feedRefusedBalance(String amount) {
    return 'Залишок $amount';
  }

  @override
  String get feedDiscard => 'Відкинути';

  @override
  String get feedDiscardTitle => 'Відкинути запис?';

  @override
  String get feedDiscardWarning => 'Він є лише на цьому пристрої';

  @override
  String get feedDiscardWarningText =>
      'Повернути його буде неможливо. Якщо він потрібен, спочатку введіть його заново.';

  @override
  String get feedDiscardKeep => 'Залишити';

  @override
  String feedDiscardOf(String record) {
    return 'Відкинути запис $record';
  }

  @override
  String get feedEnterBalance => 'Ввести залишок';

  @override
  String feedEnterBalanceOf(String name) {
    return 'Ввести залишок рахунку $name';
  }

  @override
  String get entryTitle => 'Новий запис';

  @override
  String get entryTransaction => 'Операція';

  @override
  String get entryExpense => 'Витрата';

  @override
  String get entryIncome => 'Дохід';

  @override
  String get entryAmount => 'Сума';

  @override
  String get entryAccount => 'Рахунок';

  @override
  String get entryWhen => 'Коли';

  @override
  String entryToday(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Сьогодні, $timeString';
  }

  @override
  String get entryFuture => 'Цей час ще не настав. Для майбутнього є план.';

  @override
  String get entryFutureMissing => 'Виберіть поточний час або раніший.';

  @override
  String get entryEarlierMissing => 'Виберіть раніший день.';

  @override
  String get entryKind => 'Що це';

  @override
  String get entryEveryday => 'Повсякденне';

  @override
  String get entryReview => 'Розібрати пізніше';

  @override
  String get entryClosed => 'Період закрито';

  @override
  String get entryClosedText => 'Зміниться лише його факт, план не зміниться.';

  @override
  String get entryClosedReserve =>
      'План закритого періоду не зміниться. Резерв буде виправлено зараз.';

  @override
  String get entrySaveClosed => 'Зберегти в закритий період';

  @override
  String get entryOffline =>
      'Збережеться на цьому пристрої, надішлеться пізніше';

  @override
  String get entryBalanceInstead => 'Ввести залишок на рахунку';

  @override
  String get balanceTitle => 'Ввести залишок';

  @override
  String get balanceNow => 'Зараз на рахунку';

  @override
  String balanceCounted(String amount) {
    return 'За підрахунком застосунку $amount';
  }

  @override
  String get balanceKind => 'Який залишок';

  @override
  String get balanceKindAvailable => 'Доступний';

  @override
  String get balanceKindPosted => 'Проведений';

  @override
  String balanceSmallOut(String amount) {
    return '$amount піде в повсякденні витрати';
  }

  @override
  String balanceSmallIn(String amount) {
    return '$amount зменшить повсякденні витрати';
  }

  @override
  String get balanceSmallText => 'Розбирати нічого не потрібно.';

  @override
  String get balanceSaveReview => 'Зберегти й розібрати';

  @override
  String get balanceSaveLater => 'Зберегти, розібрати пізніше';

  @override
  String balanceLargeOut(String amount) {
    return '$amount не враховано';
  }

  @override
  String balanceLargeOutText(String threshold) {
    return 'Це не менше за ваш поріг $threshold. Після збереження сума чекатиме в розборі.';
  }

  @override
  String balanceLargeIn(String amount) {
    return '$amount звідкись надійшло';
  }

  @override
  String balanceLargeInText(String threshold) {
    return 'Це не менше за ваш поріг $threshold. Після збереження сума чекатиме в розборі як надходження.';
  }

  @override
  String get breakdownUntilPayout => 'До виплати';

  @override
  String breakdownPerDay(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'залишилося $count дня',
      many: 'залишилося $count днів',
      few: 'залишилося $count дні',
      one: 'залишився $count день',
    );
    return '$amount на день, $_temp0';
  }

  @override
  String breakdownPerDayInitial(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count днів',
      few: '$count дні',
      one: '$count день',
    );
    return '$amount на день, до першої виплати $_temp0';
  }

  @override
  String breakdownDelayed(String date) {
    return 'Виплата затримується, очікувалася $date';
  }

  @override
  String get breakdownAccounts => 'Повсякденні рахунки';

  @override
  String get breakdownReserve => 'Резерв на непередбачене';

  @override
  String get breakdownContributions => 'Ще не відкладені внески';

  @override
  String get breakdownPayments => 'Несплачені платежі';

  @override
  String breakdownPayment(String date) {
    return 'Платіж $date';
  }

  @override
  String get breakdownNotCounted => 'Тут не враховано';

  @override
  String get breakdownNotCountedText =>
      'Наступну виплату і гроші, які вам винні.';

  @override
  String get breakdownNotCountedPayout => 'Гроші наступної виплати.';

  @override
  String get breakdownNotCountedNoIncome => 'Гроші, які вам винні.';

  @override
  String breakdownNextPeriod(String date) {
    return 'Платежі з $date належать до наступного періоду';
  }

  @override
  String get breakdownNextPeriodText => 'Тут їх не віднято.';

  @override
  String get reviewEmpty => 'Розбирати нічого';

  @override
  String get reviewEmptyText => 'Тут з’являться великі й незрозумілі операції.';

  @override
  String get reviewNote => 'У залишках вони вже є. Скажіть, що це було.';

  @override
  String get reviewOfflineText =>
      'Подивитися можна зараз, а вирішити й скасувати — коли з’явиться з’єднання.';

  @override
  String get reviewUnsentText =>
      'Якщо щось із цього потрібно розібрати, воно з’явиться тут після надсилання.';

  @override
  String get reviewEveryday => 'Позначити повсякденною';

  @override
  String get reviewKeepLarge => 'Інше велике';

  @override
  String get reviewKeepIncome => 'Інший дохід';

  @override
  String get reviewBalanceLower => 'Залишок менший, ніж порахував застосунок.';

  @override
  String get reviewBalanceHigher =>
      'Залишок більший, ніж порахував застосунок.';

  @override
  String reviewThreshold(String threshold) {
    return 'Не менше за ваш поріг $threshold.';
  }

  @override
  String reviewBelowThreshold(String threshold) {
    return 'Менше за ваш поріг $threshold, але ще чекає на ваше рішення.';
  }

  @override
  String get reviewWaits => 'Чекає на розбір';

  @override
  String get reviewWaitsText => 'Скажіть у розділі «Розбір», що це було.';

  @override
  String get backToReview => 'Повернути в розбір';

  @override
  String get reviewExpenseNow =>
      'Зараз вона в повсякденних витратах, поки ви не скажете, що це інше.';

  @override
  String get reviewIncomeNow =>
      'Зараз зменшує повсякденні витрати, як повернення коштів. «Інший дохід» це скасує.';

  @override
  String get reviewSavingsAccount =>
      'Це ощадний рахунок: повсякденні витрати не зміняться.';

  @override
  String get reviewForgotExpense =>
      'Забули записати витрату після минулого залишку? Додайте її на цей рахунок із часом оплати, не «зараз»: різниця зменшиться.';

  @override
  String get reviewForgotIncome =>
      'Забули записати дохід після минулого залишку? Додайте його на цей рахунок із часом, коли він надійшов, не «зараз»: різниця зменшиться.';

  @override
  String get reviewAgain => 'Знову чекає на розбір.';

  @override
  String reviewDoneEveryday(String amount) {
    return '$amount: тепер повсякденна';
  }

  @override
  String reviewDoneLarge(String amount) {
    return '$amount: інше велике';
  }

  @override
  String reviewDoneIncome(String amount) {
    return '$amount: інший дохід';
  }

  @override
  String reviewDoneBefore(String amount) {
    return '$amount: уже розібрано';
  }

  @override
  String get duplicateTitle => 'Схоже, це та сама операція';

  @override
  String get duplicateHold => 'Схоже на блокування і його списання';

  @override
  String get duplicateWhyHold =>
      'Спочатку банк заблокував гроші, потім провів операцію.';

  @override
  String get duplicateWhyUnknown =>
      'Перша — різниця в залишку, яку ви вже розібрали. Друга може бути тим, чого бракувало.';

  @override
  String get duplicateWhyPhones => 'Її побачили два ваші телефони.';

  @override
  String get duplicateWhyStatements => 'В іншій виписці банк описав її інакше.';

  @override
  String get duplicateWhySources =>
      'Рахунок, сума й день збігаються або близькі.';

  @override
  String get duplicateCounted => 'враховано';

  @override
  String get duplicateNotCounted => 'ще не враховано';

  @override
  String get duplicateMerge => 'Об’єднати';

  @override
  String get duplicateDifferent => 'Це різні';

  @override
  String get duplicateMergeSame =>
      '«Об’єднати»: це одна операція, її враховано один раз, як зараз.';

  @override
  String duplicateMergeKeeps(String amount) {
    return '«Об’єднати»: це одна операція, її буде враховано один раз. Суми відрізняються: залишиться $amount.';
  }

  @override
  String duplicateMergeAmount(String amount) {
    return '«Об’єднати»: це одна операція, її буде враховано один раз. Суми відрізняються: стане $amount.';
  }

  @override
  String duplicatePurposeStays(String purpose) {
    return 'Її призначення залишиться: $purpose.';
  }

  @override
  String get duplicateDifferentText =>
      '«Це різні»: другу теж буде враховано. Скасувати це не можна.';

  @override
  String duplicateMerged(String amount) {
    return '$amount: одна операція';
  }

  @override
  String get duplicateMergedText =>
      'Її враховано один раз. Якщо це помилка, роз’єднайте її зараз тут або пізніше на сторінці операції. Тоді буде враховано обидві, кожну з призначенням, яке було до об’єднання, або друга чекатиме в розборі. Більше про це не запитаємо.';

  @override
  String get duplicateSeparate => 'Роз’єднати';

  @override
  String duplicateKept(String amount) {
    return '$amount: дві операції';
  }

  @override
  String duplicateKeptText(String name, String date) {
    return 'Враховано обидві. Друга: $name ($date).';
  }

  @override
  String get duplicateKeptWaits =>
      'Враховано обидві. Скажіть, що це була за друга операція.';

  @override
  String duplicateMoved(String amount) {
    return 'Перша, $amount, уже перемістила гроші в накопиченнях або між рахунками, з цією сумою. Відкрийте її і виберіть «Змінити, що це було», потім об’єднайте. Або скажіть, що це різні.';
  }

  @override
  String duplicateMovedApart(String amount) {
    return 'Вона вже перемістила гроші в накопиченнях або між рахунками, із сумою $amount. Виберіть «Змінити, що це було» на її сторінці, потім роз’єднайте.';
  }

  @override
  String duplicatesWaiting(int count) {
    return 'Схожі на повтор: $count';
  }

  @override
  String get duplicatesWaitingText =>
      'Поки ви не вирішили, враховано й видно лише першу з двох.';

  @override
  String get duplicatesOpen => 'Відкрити розбір';

  @override
  String reviewLateExpense(String amount) {
    return 'Після того як ви розібрали різницю $amount, додалися витрати, які були до того залишку. Якщо якусь із них ви внесли вручну і вона вже входить у ці $amount, видаліть її. Інакше скажіть, звідки надійшли гроші.';
  }

  @override
  String reviewLateIncome(String amount) {
    return 'Після того як ви розібрали різницю $amount, додалися доходи, які були до того залишку. Якщо якийсь із них ви внесли вручну і він уже входить у ці $amount, видаліть його. Інакше скажіть, на що пішли гроші.';
  }

  @override
  String get staleHold => 'давно не проведено';

  @override
  String staleHoldSince(String date) {
    return 'заблоковано з $date';
  }

  @override
  String get staleHoldText =>
      '«Банк скасував»: гроші знову ваші, скасувати це не можна. «Залишити»: нічого не зміниться, і більше про це не запитаємо.';

  @override
  String get staleHoldCancel => 'Банк скасував';

  @override
  String get staleHoldKeep => 'Залишити';

  @override
  String staleHoldCancelled(String amount) {
    return '$amount: скасовано банком';
  }

  @override
  String staleHoldKept(String amount) {
    return '$amount: блокування залишається';
  }

  @override
  String get staleHoldUsed =>
      'Від нього залежить щось іще: виплата або накопичення. Відкрийте операцію і спочатку змініть це або залиште блокування.';

  @override
  String get staleHoldClosed =>
      'Ним сплачено щось у закритому періоді. Його можна лише залишити.';

  @override
  String get duplicateMergeLater =>
      'Роз’єднати можна й пізніше, на сторінці операції.';

  @override
  String get duplicateMergeAnswers =>
      '«Об’єднати» відповість і на те, що це було: перша стане повсякденною, як ви її внесли.';

  @override
  String get duplicateOpenFirst => 'Відкрити першу';

  @override
  String get duplicateOpenSecond => 'Відкрити другу';

  @override
  String duplicateSecondWaits(String name, String date) {
    return 'Друга чекає на вашу відповідь у розборі: $name ($date).';
  }

  @override
  String get joinedTitle => 'З чого вона складається';

  @override
  String get joinedText =>
      'Її враховано один раз. Якщо роз’єднати, буде враховано обидві, кожну з призначенням, яке було до об’єднання. Якщо повернути його вже не можна, друга чекатиме в розборі. Об’єднати їх знову буде неможливо.';

  @override
  String get joinedClosed =>
      'З нею пораховано закритий період, тому роз’єднати її не можна.';

  @override
  String joinedSources(String first, String last) {
    return '$first і $last';
  }

  @override
  String reviewLateExpenseOne(String sorted, String amount, String date) {
    return 'Після того як ви розібрали різницю $sorted, додалася витрата $amount від $date';
  }

  @override
  String reviewLateIncomeOne(String sorted, String amount, String date) {
    return 'Після того як ви розібрали різницю $sorted, додався дохід $amount від $date';
  }

  @override
  String reviewLateExpenseDelete(String amount) {
    return 'Якщо вона вже входить у ці $amount, видаліть її. Інакше скажіть, звідки надійшли гроші.';
  }

  @override
  String reviewLateIncomeDelete(String amount) {
    return 'Якщо він уже входить у ці $amount, видаліть його. Інакше скажіть, на що пішли гроші.';
  }

  @override
  String get reviewLateExpenseBank =>
      'Разом це більше, ніж бракувало. Скажіть, звідки надійшла решта грошей.';

  @override
  String get reviewLateIncomeBank =>
      'Разом це більше, ніж виявилося зайвим. Скажіть, на що пішла решта грошей.';

  @override
  String get reviewLateExpenseOpen => 'Відкрити витрату';

  @override
  String get reviewLateIncomeOpen => 'Відкрити дохід';

  @override
  String get reviewLateHistoryOpen => 'Відкрити історію рахунку';

  @override
  String get staleHoldTitle => 'Що сталося з цим блокуванням?';

  @override
  String get staleHoldPaid =>
      'Якщо банк скасував блокування, платіж, який ним сплачено, знову стане несплаченим.';

  @override
  String staleHoldDebt(String kind, String name) {
    return 'Якщо банк скасував блокування, запис «$kind» ($name) теж видалиться.';
  }

  @override
  String get staleHoldDebtOff =>
      'Якщо банк скасував блокування, борг за ним у модулі «Борги» теж видалиться.';

  @override
  String get staleHoldTransfer =>
      'Це одна сторона переказу. Якщо банк скасував блокування, зникне лише вона, друга залишиться в операціях.';

  @override
  String get paymentAdd => 'Додати платіж';

  @override
  String get paymentNew => 'Новий платіж';

  @override
  String get paymentKind => 'Обов’язковий платіж';

  @override
  String get paymentAddIt => 'Додати платіж';

  @override
  String get paymentNoAccount =>
      'Спочатку додайте рахунок: платежі списуються з нього.';

  @override
  String get paymentHowOften => 'Як часто';

  @override
  String get paymentEveryPeriod => 'Щоперіоду';

  @override
  String get paymentEveryPeriods => 'Раз на кілька періодів';

  @override
  String get paymentOnceAYear => 'Раз на рік';

  @override
  String get paymentOnDates => 'За датами';

  @override
  String get paymentPeriodIs => 'Період — від виплати до виплати.';

  @override
  String get paymentEvery => 'Раз на';

  @override
  String paymentPeriods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count періоду',
      many: '$count періодів',
      few: '$count періоди',
      one: '$count період',
    );
    return '$_temp0';
  }

  @override
  String get paymentMonth => 'Місяць';

  @override
  String get paymentMonthMissing => 'Виберіть місяць платежу.';

  @override
  String get paymentDay => 'День';

  @override
  String get paymentDayMissing => 'Виберіть день платежу.';

  @override
  String get paymentStart => 'Починаючи з';

  @override
  String paymentFirst(String date) {
    return '$date — перший платіж.';
  }

  @override
  String paymentMissed(String date) {
    return '$date вже минуло';
  }

  @override
  String get paymentMissedText =>
      'Цей платіж не віднімається від «можна витратити».';

  @override
  String get paymentMissedCount => 'Врахувати і його';

  @override
  String get paymentUntil => 'До якого дня';

  @override
  String get paymentNoEnd => 'Без дати завершення';

  @override
  String get paymentNoEndSet => 'Прибрати дату завершення';

  @override
  String paymentEndEarly(String date) {
    return 'Виберіть $date або пізніший день.';
  }

  @override
  String get paymentDateAdd => 'Додати дату';

  @override
  String paymentDateDelete(String date) {
    return 'Видалити $date';
  }

  @override
  String get paymentDatesMissing => 'Додайте дату.';

  @override
  String paymentDateEarly(String date) {
    return '$date — ще до дня зміни. Виберіть раніший день у полі «З якого дня».';
  }

  @override
  String get paymentFromHint =>
      'Платежі до цього дня залишаться такими, як були.';

  @override
  String paymentEveryPeriodOn(String day) {
    return 'щоперіоду, $day';
  }

  @override
  String paymentEveryPeriodsOn(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'раз на $count періоду',
      many: 'раз на $count періодів',
      few: 'раз на $count періоди',
      one: 'раз на $count період',
    );
    return '$_temp0, $day';
  }

  @override
  String paymentOnceAYearOn(String date) {
    return 'раз на рік, $date';
  }

  @override
  String paymentDatesOn(String dates) {
    return '$dates';
  }

  @override
  String paymentUntilOn(String date) {
    return 'до $date включно';
  }

  @override
  String get paymentsNow => 'Платежі цього періоду';

  @override
  String get paymentsMonth => 'Платежі на місяць наперед';

  @override
  String get paymentUnpaid => 'Ще не сплачено';

  @override
  String get paymentUnpaidAhead => 'Наступний період, ще не сплачено';

  @override
  String get paymentPaid => 'Сплачено';

  @override
  String get paymentPaidAhead => 'Сплачено заздалегідь';

  @override
  String get paymentSkipped => 'Пропущено в цьому періоді';

  @override
  String get paymentOutside => 'Сплачено іншими грошима';

  @override
  String paymentLine(String date, String state) {
    return '$date · $state';
  }

  @override
  String paymentOn(String date) {
    return 'Обов’язковий платіж, $date';
  }

  @override
  String get paymentWhich => 'Якою операцією його сплачено?';

  @override
  String paymentExpenseOn(String account) {
    return 'Витрата, $account';
  }

  @override
  String get paymentLooksRight => 'підходить';

  @override
  String get paymentChoose => 'Вибрати операцію';

  @override
  String get paymentChooseOther => 'Вибрати іншу операцію';

  @override
  String get paymentPaidWith => 'Сплачено цією операцією';

  @override
  String get paymentPaidWithout => 'Сплачено, без операції';

  @override
  String get paymentMarkPaid => 'Позначити сплаченим';

  @override
  String get paymentMarkPaidAhead => 'Позначити сплаченим заздалегідь';

  @override
  String get paymentMarkUnpaid => 'Позначити несплаченим';

  @override
  String get paymentSkip => 'Пропустити в цьому періоді';

  @override
  String get paymentBringBack => 'Повернути';

  @override
  String get paymentNotCounted => 'Не враховується в цьому періоді';

  @override
  String paymentNext(String date) {
    return 'Наступний — $date, план не змінюється.';
  }

  @override
  String get paymentPlanSame => 'План не змінюється.';

  @override
  String get paymentNextPeriod => 'Він належить до наступного періоду';

  @override
  String get paymentNextPeriodText =>
      'Виплата затримується. Якщо позначити його зараз, у новому періоді він уже буде сплаченим.';

  @override
  String get paymentSettled => 'Він не віднімається від «можна витратити»';

  @override
  String get paymentLinked => 'До нього прив’язано операцію.';

  @override
  String get paymentGone => 'Цього платежу більше немає в поточному періоді';

  @override
  String get paymentChanged => 'Платіж змінився';

  @override
  String get paymentChangedText => 'Поверніться і відкрийте його знову.';

  @override
  String paymentIsThis(String name) {
    return 'Це платіж «$name»?';
  }

  @override
  String paymentPlanHas(String amount, String date) {
    return 'У плані $date: $amount.';
  }

  @override
  String get paymentYes => 'Так, сплачено';

  @override
  String get paymentOpen => 'Відкрити платіж';

  @override
  String paymentConfirmed(String name) {
    return 'Платіж «$name» позначено сплаченим';
  }

  @override
  String get undo => 'Скасувати';

  @override
  String get alreadyReviewed => 'Операцію вже розібрано';

  @override
  String get alreadyReviewedText =>
      'У неї інше призначення. Якщо платіж сплачено, позначте його без операції.';

  @override
  String planWas(String amount) {
    return 'було $amount';
  }

  @override
  String get planFromHint => 'У закритих періодах залишиться попередній план.';

  @override
  String get everydayNotSet => 'не задано';

  @override
  String get everydayWhat => 'їжа, транспорт та інші дрібниці';

  @override
  String get everydayEach => 'На кожен період';

  @override
  String get everydayEachText =>
      'на кожен період: їжа, транспорт та інші дрібниці';

  @override
  String get everydayMissing => 'Введіть суму, можна 0.';

  @override
  String everydaySpentSince(String date) {
    return 'Витрачено з $date';
  }

  @override
  String everydayOver(String amount) {
    return 'На $amount більше, ніж у плані.';
  }

  @override
  String get everydayBack => 'Повернулося більше, ніж витрачено.';

  @override
  String everydayUsually(String amount) {
    return 'Зазвичай ви витрачаєте $amount';
  }

  @override
  String everydayAverage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Середнє за $count закритого періоду.',
      many: 'Середнє за $count закритих періодів.',
      few: 'Середнє за $count закриті періоди.',
      one: 'Середнє за $count закритий період.',
    );
    return '$_temp0';
  }

  @override
  String get everydayUse => 'Взяти як нову суму';

  @override
  String get everydayNoData => 'Недостатньо даних';

  @override
  String get everydayNoDataText => 'Потрібен хоча б 1 закритий період.';

  @override
  String get incomeExpected => 'Очікуваний дохід';

  @override
  String get incomeRate => 'Ставка × години';

  @override
  String get incomeUsual => 'Звичайний дохід';

  @override
  String get incomeCautious => 'Обережний дохід';

  @override
  String get incomeCautiousHint => 'Скільки надійде навіть у невдалий місяць.';

  @override
  String get incomeUsualTitle => 'Звичайний';

  @override
  String get incomeCautiousTitle => 'Обережний';

  @override
  String get incomeRateOne => 'Ставка';

  @override
  String get incomeHours => 'Години';

  @override
  String get incomeEach => 'Кожна виплата';

  @override
  String get incomeMissing => 'Введіть звичайний і обережний дохід.';

  @override
  String get incomeRateMissing => 'Введіть ставки й години.';

  @override
  String get incomeCautiousAbove =>
      'Обережний дохід не може бути більшим за звичайний.';

  @override
  String get incomeCautiousAboveMissing => 'Зменште обережний дохід.';

  @override
  String get incomeTooLarge => 'Ця сума завелика.';

  @override
  String get incomeTooLargeMissing => 'Введіть менший дохід.';

  @override
  String get payoutsSetUp => 'Налаштувати виплати';

  @override
  String get payoutsAreSetUp =>
      'Виплати вже налаштовано. Змінити їх можна в плані.';

  @override
  String get payoutsNeedAccount => 'Спочатку додайте рахунок';

  @override
  String get payoutsNeedAccountText =>
      'Виплати надходять на один із ваших рахунків.';

  @override
  String get payoutDay => 'День виплати';

  @override
  String payoutDayOf(String day) {
    return '$day число';
  }

  @override
  String dayOfMonth(String day) {
    return '$day число';
  }

  @override
  String get payoutDayMissing => 'Виберіть день виплати.';

  @override
  String get payoutDayShort => 'У короткому місяці — його останній день.';

  @override
  String get payoutAccount => 'Надходить на рахунок';

  @override
  String payoutDayStays(String date) {
    return 'Виплата $date залишається';
  }

  @override
  String payoutDayStaysThen(String date, String next) {
    return 'Виплата $date залишається, наступна $next';
  }

  @override
  String get payoutDayStaysText => 'Новий день діє з виплати після найближчої.';

  @override
  String get planChange => 'Зміна плану';

  @override
  String get planChangeSave => 'Зберегти зміну';

  @override
  String get planFrom => 'З якого дня';

  @override
  String get planReason => 'Причина';

  @override
  String get planReasonMissing => 'Напишіть причину.';

  @override
  String get planReasonRefused => 'У причині не більше ніж 1000 символів.';

  @override
  String get planUnchanged => 'Поки нічого не змінилося.';

  @override
  String get planClosed => 'Закриті періоди не переписуються';

  @override
  String get planClosedText => 'Виберіть день поточного періоду або пізніший.';

  @override
  String planIncomeOf(String usual, String cautious) {
    return 'звичайний $usual, обережний $cautious';
  }

  @override
  String planLater(String date, String content) {
    return 'з $date: $content';
  }

  @override
  String get planStart => 'Почніть із доходу';

  @override
  String get planSchedule => 'графік виплат';

  @override
  String get planReserve => 'резерв на непередбачене';

  @override
  String get planCushion => 'подушка безпеки';

  @override
  String get roadTitle => 'Дорога попереду';

  @override
  String roadText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Вільні гроші після кожної з $count виплат',
      many: 'Вільні гроші після кожної з $count виплат',
      few: 'Вільні гроші після кожної з $count виплат',
      one: 'Вільні гроші після найближчої виплати',
    );
    return '$_temp0';
  }

  @override
  String get roadUsual => 'звичайний';

  @override
  String get roadCautious => 'обережний';

  @override
  String roadUsualOf(String amount) {
    return 'звичайний $amount';
  }

  @override
  String roadCautiousOf(String amount) {
    return 'обережний $amount';
  }

  @override
  String roadChart(
    String usualFrom,
    String from,
    String usualTo,
    String to,
    String cautiousFrom,
    String cautiousTo,
  ) {
    return 'Графік. За звичайного доходу на $from — $usualFrom, на $to — $usualTo. За обережного доходу від $cautiousFrom до $cautiousTo.';
  }

  @override
  String roadShort(String amount, String date) {
    return '$date забракне $amount, якщо дохід обережний';
  }

  @override
  String roadShortUsual(String amount, String date) {
    return '$date забракне $amount навіть за звичайного доходу';
  }

  @override
  String roadRunsOut(String date) {
    return 'Гроші закінчаться $date';
  }

  @override
  String roadIncomeZeroFrom(String date) {
    return 'З $date дохід 0.';
  }

  @override
  String roadFirstShort(String date) {
    return 'За обережного доходу $date буде перша нестача.';
  }

  @override
  String get roadOverstated =>
      'Прогноз без резерву на непередбачене, найімовірніше завищений';

  @override
  String get roadUnsent => 'У прогнозі немає записів, які ще не надіслано.';

  @override
  String get payouts => 'Виплати';

  @override
  String get payoutsFree => 'Вільно після виплати';

  @override
  String payoutsShowAll(int count) {
    return 'Показати всі $count';
  }

  @override
  String get payoutsShowFewer => 'Показати менше';

  @override
  String payoutFreeOf(String day) {
    return '$day, вільно після виплати';
  }

  @override
  String get payoutDelayed => 'затримується';

  @override
  String payoutShort(String amount) {
    return 'Забракне $amount';
  }

  @override
  String get payoutIncomeZero => 'Дохід 0';

  @override
  String payoutCorridor(String from, String to) {
    return 'від $from до $to';
  }

  @override
  String get payoutPayments => 'Обов’язкові платежі';

  @override
  String get payoutEveryday => 'Повсякденні витрати';

  @override
  String get payoutEvents => 'Річні події';

  @override
  String get payoutLine => 'Для людей і на непередбачене';

  @override
  String get payoutContributions => 'Внески в скарбнички й подушку';

  @override
  String payoutOn(String date) {
    return 'Виплата $date';
  }

  @override
  String payoutUntil(String date) {
    return 'До $date';
  }

  @override
  String payoutShortCautious(String amount) {
    return 'Забракне $amount, якщо дохід обережний';
  }

  @override
  String payoutShortUsual(String amount) {
    return 'Забракне $amount навіть за звичайного доходу';
  }

  @override
  String get payoutDelayedTitle => 'Затримується';

  @override
  String payoutDelayedText(String date) {
    return 'Очікувалася $date, ще не підтверджена.';
  }

  @override
  String get payoutFreeBefore => 'Вільно до виплати';

  @override
  String get payoutFreeAfter => 'Вільно після';

  @override
  String get payoutCanSpend => 'Можна витратити до неї';

  @override
  String get payoutEverydayLeft => 'Повсякденні витрати до неї';

  @override
  String get payoutGoesOut => 'Що піде';

  @override
  String get payoutNothingOut =>
      'Платежів і повсякденних витрат ще не заплановано.';

  @override
  String get payoutGone => 'Цієї виплати більше немає в прогнозі';

  @override
  String get accountInUse => 'Рахунок використовується в плані';

  @override
  String accountInUseText(String items) {
    return 'Спочатку виберіть у розділі «План» інший рахунок для: $items.';
  }

  @override
  String get planStartText => 'День виплати, звичайна й обережна сума.';

  @override
  String get today => 'Сьогодні';

  @override
  String get historyEmpty => 'Операцій поки немає';

  @override
  String get historyEmptyText => 'Додайте першу вручну.';

  @override
  String get historyAdd => 'Додати операцію';

  @override
  String get historyUnsent => 'Ще не все надіслано';

  @override
  String get historyUnsentText =>
      'Введене без з’єднання з’явиться тут після надсилання.';

  @override
  String get historyAccountGone => 'Цього рахунку більше немає';

  @override
  String get historyAccountGoneText => 'Його видалено.';

  @override
  String get transactionUnknown => 'Не враховано';

  @override
  String get transactionEveryday => 'повсякденне';

  @override
  String get transactionOther => 'інше велике';

  @override
  String get transactionOtherIncome => 'інший дохід';

  @override
  String get transactionTransfer => 'переказ між своїми рахунками';

  @override
  String get reviewKeepTransfer => 'Залишити переказом';

  @override
  String get reviewTransfer =>
      'Це переказ між вашими рахунками: він не вважається ні витратою, ні доходом.';

  @override
  String reviewDoneTransfer(String amount) {
    return '$amount: переказ між своїми рахунками';
  }

  @override
  String get transactionPurposeChanged => 'Призначення змінено';

  @override
  String get transactionToReview => 'чекає на розбір';

  @override
  String get transactionHold => 'заблоковано';

  @override
  String get transactionSource => 'Джерело';

  @override
  String get transactionHistory => 'Історія';

  @override
  String get transactionRecorded => 'Записано';

  @override
  String get transactionAmountChanged => 'Суму виправлено';

  @override
  String get transactionAccountChanged => 'Рахунок змінено';

  @override
  String get transactionMomentChanged => 'Час змінено';

  @override
  String get transactionNoAccount => 'рахунок, якого вже немає';

  @override
  String transactionBecameSpoken(String was, String became) {
    return 'було $was, стало $became';
  }

  @override
  String get transactionLocked => 'Її не можна ні змінити, ні видалити';

  @override
  String get entryAccountGone => 'Цей рахунок видалено або він в архіві.';

  @override
  String get entryAccountMissing => 'Виберіть інший рахунок.';

  @override
  String get historyNotLoaded => 'Операції ще не завантажено';

  @override
  String get historyNotLoadedText => 'Вони з’являться, щойно буде з’єднання.';

  @override
  String get transactionLockedPayout => 'Це виплата: від неї рахується план.';

  @override
  String get transactionLockedPayoutClosed =>
      'Це виплата закритого періоду: виправити її вже не можна.';

  @override
  String get correctLockedHold =>
      'Банк ще не провів її, тому сума й дата можуть змінитися. Якщо банк її скасував, видаліть її.';

  @override
  String get correctLockedHoldSide =>
      'Банк ще не провів її або другу сторону, тому сума й дата можуть змінитися. Якщо банк її скасував, видаліть її.';

  @override
  String get correctLockedUnknown =>
      'Це різниця між залишком і тим, що порахував застосунок: суму й дату задає залишок.';

  @override
  String get payoutLockedTitle => 'Видалити не можна: це виплата';

  @override
  String get payoutLockedText => 'Суму можна виправити, операцію — замінити.';

  @override
  String get transactionCovered => 'Чим покрито';

  @override
  String transactionSavedIn(String name) {
    return 'Відкладено в «$name»';
  }

  @override
  String correctBothSides(String account) {
    return 'Сума й дата зміняться для обох сторін переказу, рахунок — лише для цієї: $account.';
  }

  @override
  String correctDayBothSides(String account) {
    return 'Дата зміниться для обох сторін переказу, рахунок — лише для цієї: $account.';
  }

  @override
  String get correctAccountFixed =>
      'Рахунок залишається: на ньому накопичення цієї операції.';

  @override
  String get correctSplitFixed =>
      'Суму розподілено між кількома скарбничками. Щоб виправити її, спочатку скасуйте призначення, потім розподіліть суму заново.';

  @override
  String get correctCancelled =>
      'Призначення скасовано. Виправте суму, потім розподіліть її заново.';

  @override
  String get correctUnknownFixed =>
      'Дата й рахунок залишаються: їх задає залишок.';

  @override
  String get correctPayoutNote =>
      'Виплата отримає ту саму суму, від неї рахується план. Дата й рахунок залишаються.';

  @override
  String get correctPayoutClosed =>
      'Період цієї виплати закрито. Сума залишається як є.';

  @override
  String get correctPayoutClosedNote => 'Період цієї виплати закрито.';

  @override
  String get correctAllRecords =>
      'Вона складається з кількох записів, зміняться всі. Щоб виправити один, спочатку роз’єднайте їх.';

  @override
  String get correctCheck =>
      'Перевірте, що зміниться, і натисніть кнопку ще раз.';

  @override
  String effectSpent(String name) {
    return '$name: витрачено';
  }

  @override
  String get effectPayout => 'Виплата';

  @override
  String get effectLineLeft => 'Люди й непередбачене: залишилося';

  @override
  String effectUnpaid(String name) {
    return '$name: платіж знову стане несплаченим.';
  }

  @override
  String effectStaysPaid(String name) {
    return '$name: платіж залишиться сплаченим, його період закрито.';
  }

  @override
  String effectEveryday(String amount) {
    return '$amount вважатиметься повсякденною витратою.';
  }

  @override
  String get deleteHold => 'Вона вважатиметься скасованою банком.';

  @override
  String get deleteHoldSide =>
      'Видалиться лише ця сторона, як скасована банком. Друга залишиться й чекатиме в розборі.';

  @override
  String get deletePostedSide =>
      'Видалиться лише ця сторона. Друга, яку банк ще не провів, залишиться. Якщо сума велика, вона чекатиме в розборі.';

  @override
  String get cancelFirst => 'Спочатку скасуйте призначення.';

  @override
  String get giveBackFirst => 'Спочатку поверніть гроші в накопичення.';

  @override
  String get deleteSavedTitle => 'Цей переказ змінив ваші накопичення';

  @override
  String get deleteThenOneSide =>
      'Потім видалиться лише ця сторона, друга залишиться.';

  @override
  String get deleteUnknown =>
      'Вона стане повсякденною, і більше про неї не запитаємо.';

  @override
  String deleteJoined(int count) {
    return 'Об’єднаних записів: $count';
  }

  @override
  String get deleteJoinedText =>
      'Якщо об’єднали помилково, роз’єднайте: залишаться всі операції, знову об’єднати їх буде неможливо. «Видалити» видалить усі записи.';

  @override
  String get deleteIf => 'Якщо видалити';

  @override
  String get deleteAllText => 'Повернути записи буде неможливо.';

  @override
  String duplicateSeparateOf(String record) {
    return 'Роз’єднати: $record';
  }

  @override
  String get assignCancelled => 'Призначення скасовано';

  @override
  String get assignCancelTitle => 'Скасувати призначення?';

  @override
  String get assignCancelStays =>
      'Операція залишиться. Вона стане повсякденною або чекатиме в розборі, якщо вона велика чи вирішувалася там.';

  @override
  String get assignCancelTransfer =>
      'Переказ між вашими рахунками залишиться. Якщо ви вирішували щодо нього в розборі, він знову чекатиме там.';

  @override
  String get assignCancelChanged => 'Тепер це інше';

  @override
  String get assignCancelChangedText =>
      'Її призначення вже змінилося. Подивіться на сторінці операції.';

  @override
  String cancelledSaved(String amount, String name) {
    return 'Із «$name» прибрано $amount.';
  }

  @override
  String cancelledPayment(String name) {
    return '«$name» знову не сплачено.';
  }

  @override
  String cancelledEvent(String name) {
    return 'Вона більше не вважається витратою на «$name».';
  }

  @override
  String get cancelledPeople =>
      'Вона більше не використовує суму для людей і на непередбачене та резерв.';

  @override
  String historyTied(String amount) {
    return 'До цього рахунку прив’язано $amount.';
  }

  @override
  String get historyArchived => 'Не враховується в підрахунках';

  @override
  String get historyArchivedText => 'Рахунок в архіві. Історія залишається.';

  @override
  String get transactionWrongExpense =>
      'Витрата замість доходу? Видаліть запис і введіть заново.';

  @override
  String get transactionWrongIncome =>
      'Дохід замість витрати? Видаліть запис і введіть заново.';

  @override
  String get transactionGone => 'Цієї операції більше немає';

  @override
  String get transactionGoneText => 'Її видалили на іншому пристрої.';

  @override
  String get transactionEdit => 'Змінити';

  @override
  String transactionWas(String amount) {
    return 'було $amount';
  }

  @override
  String get transactionUnconfirmed =>
      'Можливо, зміну вже збережено. Повторіть, щоб дізнатися.';

  @override
  String get transactionNotSaved => 'Не збережено';

  @override
  String get transactionNotSavedText =>
      'Операцію або рахунок видалили на іншому пристрої.';

  @override
  String get transferLocked => 'Її не можна змінити';

  @override
  String get transferName => 'Переказ';

  @override
  String transferTo(String account) {
    return 'Переказ на рахунок «$account»';
  }

  @override
  String transferFrom(String account) {
    return 'Переказ із рахунку «$account»';
  }

  @override
  String transferRoute(String from, String to) {
    return 'з рахунку «$from» на рахунок «$to»';
  }

  @override
  String get transferOtherSide => 'Друга сторона';

  @override
  String transferJoined(String amount) {
    return 'Об’єднано в переказ: $amount';
  }

  @override
  String transferJoinedText(String from, String to) {
    return 'З рахунку «$from» на рахунок «$to». Другу сторону застосунок знайшов сам.';
  }

  @override
  String get transferOpen => 'Відкрити';

  @override
  String get transferHide => 'Сховати';

  @override
  String get transferChanged => 'Переказ змінився на іншому пристрої';

  @override
  String get transferChangedText =>
      'Перевірте, що видалиться, і натисніть кнопку ще раз.';

  @override
  String get reviewSeparate => 'Це різні операції';

  @override
  String transactionIncludedBoth(
    String first,
    String firstMoment,
    String second,
    String secondMoment,
  ) {
    return 'На $firstMoment вказано залишок рахунку «$first», на $secondMoment — рахунку «$second». Операції до цього часу в них уже враховано, і вони їх не змінюють.';
  }

  @override
  String savingsUsedSpent(String items) {
    return '$items: гроші вже витрачено. Спочатку скасуйте цю витрату: вона в історії скарбнички.';
  }

  @override
  String savingsUsedGone(String items) {
    return '$items: у плані цього більше немає, тому змінити ці гроші не можна. Операція залишиться як є.';
  }

  @override
  String savingsUsedOpen(String name) {
    return 'Відкрити «$name»';
  }

  @override
  String get savingsUsedFirst => 'Спочатку скасуйте витрату цих грошей.';

  @override
  String get transferDeleteTitle => 'Видалити переказ?';

  @override
  String get transferDeleteBoth =>
      'Видаляться обидва записи, повернути їх буде неможливо.';

  @override
  String get transferDeleteApart =>
      'Якщо це були дві різні операції, додайте кожну заново з тією самою сумою і датою: вони залишаться окремими.';

  @override
  String get transferDeleteSaved =>
      'Накопичене в цілі або подушці, до якої він належав, теж зміниться.';

  @override
  String get savingsUsed => 'Ці накопичення вже не можна змінити';

  @override
  String get transactionDeleteTitle => 'Видалити операцію?';

  @override
  String get transactionDeleted => 'Операцію видалено';

  @override
  String get transactionDeleteText => 'Видалення не можна скасувати.';

  @override
  String get transactionEffect => 'Що зміниться';

  @override
  String transactionStays(String account, String amount) {
    return '$account: залишиться $amount';
  }

  @override
  String transactionIncluded(String account, String moment) {
    return 'На $moment вказано залишок рахунку «$account». Операції до цього часу в ньому вже враховано, і вони його не змінюють.';
  }

  @override
  String get planNote => 'Зміни тут не переписують закритих періодів.';

  @override
  String get planSaved => 'План збережено';

  @override
  String get planUnconfirmed =>
      'Можливо, уже додано. Повторіть, щоб дізнатися: вдруге не додасться.';

  @override
  String get planGone => 'Цього більше немає в плані';

  @override
  String get planGoneText => 'Це або його рахунок видалили на іншому пристрої.';

  @override
  String get planDelete => 'Видалити з плану';

  @override
  String get planDeleteTitle => 'Видалити з плану?';

  @override
  String get planDeleteHint => 'У закритих періодах усе залишиться.';

  @override
  String get planDeleted => 'Видалено з плану';

  @override
  String planDeletedFrom(String date) {
    return 'Видалено з плану з $date';
  }

  @override
  String get planDeletedFromText => 'До цього дня його ще можна змінити.';

  @override
  String planDeletedMissing(String date) {
    return 'Виберіть день до $date у полі «З якого дня».';
  }

  @override
  String planDeletedLater(String date) {
    return 'з $date: видалено з плану';
  }

  @override
  String get planHistory => 'Історія плану';

  @override
  String planLastChange(String date) {
    return 'Остання зміна $date';
  }

  @override
  String planChangedFrom(String day, String date) {
    return '$day, діє з $date';
  }

  @override
  String planHistoryAdded(String name) {
    return 'Додано: $name';
  }

  @override
  String planHistoryDeleted(String name) {
    return 'Видалено: $name';
  }

  @override
  String planHistoryUndone(String name) {
    return 'Скасовано: $name';
  }

  @override
  String planReasonSaid(String reason) {
    return '«$reason»';
  }

  @override
  String get planUndoNote =>
      'Скасувати зміну можна, поки не почався наступний період.';

  @override
  String planUndoOf(String name) {
    return 'Скасувати: $name';
  }

  @override
  String get planUndoTitle => 'Скасувати зміну?';

  @override
  String get planUndoText => 'Зміна і її скасування залишаться в історії.';

  @override
  String planUndoAdded(String date) {
    return 'Те, що додано з $date, скасування прибере з плану.';
  }

  @override
  String planUndoLater(String date) {
    return 'Після скасування це буде в плані з $date';
  }

  @override
  String planUndoReserve(String isPayouts, String account) {
    String _temp0 = intl.Intl.selectLogic(isPayouts, {
      'true': 'рахунку виплат',
      'other': 'рахунку',
    });
    return 'Резерв залишиться: він буде на $_temp0 «$account».';
  }

  @override
  String get planUndoIncome => 'Без цього виплат і прогнозу не порахувати';

  @override
  String get planUndoIncomeText => 'Задати це заново можна в розділі «План».';

  @override
  String get planUndoDeleted => 'Це знову буде в плані.';

  @override
  String get planUndoRunning => 'Скасовуємо';

  @override
  String get planUndone => 'Зміну скасовано';

  @override
  String get planUndoGone => 'Цю зміну вже не можна скасувати';

  @override
  String get planUndoGoneText =>
      'План змінили на іншому пристрої, або почався новий період.';

  @override
  String planEffectMore(String amount) {
    return 'З кожної виплати залишиться на $amount більше';
  }

  @override
  String planEffectLess(String amount) {
    return 'З кожної виплати залишиться на $amount менше';
  }

  @override
  String planEffectShort(String date, String now, String was) {
    return 'За обережного доходу $date забракне $now замість $was.';
  }

  @override
  String planEffectMoves(String from, String to) {
    return 'Перша нестача буде $to, а не $from, якщо дохід обережний.';
  }

  @override
  String get planEffectNone =>
      'Нестачі більше немає навіть за обережного доходу.';

  @override
  String planEffectNew(String amount, String date) {
    return 'За обережного доходу $date забракне $amount.';
  }

  @override
  String get lineWhat => 'ліки, ремонт, допомога близьким';

  @override
  String get lineEachText => 'на кожен період, решта йде в резерв';

  @override
  String get lineOverstatedText => 'Задайте суму для людей і на непередбачене.';

  @override
  String get lineSetAmount => 'Задати суму';

  @override
  String get lineAccount => 'Тримати резерв на рахунку';

  @override
  String get lineAccountText =>
      'Що залишиться від цієї суми наприкінці періоду, залишається там як резерв.';

  @override
  String get lineNoAccount =>
      'Спочатку додайте повсякденний рахунок: на ньому зберігається резерв.';

  @override
  String get lineNoDataText =>
      'Потрібен хоча б 1 закритий період із такими витратами.';

  @override
  String get eventsNone =>
      'Відпустка, страховка, подарунки: те, що буває раз на рік.';

  @override
  String get eventAdd => 'Додати подію';

  @override
  String get eventNew => 'Нова подія';

  @override
  String get eventKind => 'Річна подія';

  @override
  String get eventAddIt => 'Додати подію';

  @override
  String get eventAmount => 'Очікувана сума';

  @override
  String get eventOnDate => 'Дата';

  @override
  String get eventInMonth => 'Місяць';

  @override
  String get eventDate => 'День';

  @override
  String get eventDateMissing => 'Виберіть день події.';

  @override
  String get eventMonthMissing => 'Виберіть місяць події.';

  @override
  String get eventMonthHint =>
      'Вона потрапить у період, де є перше число цього місяця.';

  @override
  String get eventThisPeriod =>
      'Відніметься в цьому періоді, до наступної виплати.';

  @override
  String eventFromPayout(String date) {
    return 'З виплати $date відніметься ця сума.';
  }

  @override
  String get eventRepeat => 'Повторювати';

  @override
  String get eventEveryYear => 'Щороку';

  @override
  String get eventOnce => 'Один раз';

  @override
  String eventEachYear(String date) {
    return '$date, щороку';
  }

  @override
  String eventCountsFrom(String date) {
    return 'З події $date діє ця зміна.';
  }

  @override
  String get feedAfterPlan => 'На повсякденних рахунках мінус план і резерв';

  @override
  String breakdownOn(String account) {
    return 'На рахунку $account';
  }

  @override
  String breakdownSpentOf(String day, String spent, String planned) {
    return '$day, витрачено $spent з $planned';
  }

  @override
  String breakdownSetAside(String done, String planned) {
    return 'відкладено $done з $planned';
  }

  @override
  String breakdownLine(String planned, String spent) {
    return '$planned на період, витрачено $spent';
  }

  @override
  String get reserveIn => 'У резерві';

  @override
  String reserveOn(String account) {
    return 'На рахунку $account, не входить у «можна витратити»';
  }

  @override
  String get reserveLine => 'Сума на кожен період';

  @override
  String get reserveLeft => 'Залишилося в цьому періоді';

  @override
  String get reserveLineLater => 'Діє з наступної виплати.';

  @override
  String get reserveExpenses => 'Витрати цього періоду';

  @override
  String reserveByLine(String amount) {
    return 'із суми на період $amount';
  }

  @override
  String reserveByReserve(String amount) {
    return 'з резерву $amount';
  }

  @override
  String reserveUncovered(String amount) {
    return 'не покрито $amount';
  }

  @override
  String get reserveEmpty => 'Він поповнюється сам';

  @override
  String get reserveEmptyText =>
      'Коли період закривається, сюди переходить невитрачена частина суми для людей і на непередбачене.';

  @override
  String get reserveChange => 'Змінити рахунок';

  @override
  String reserveReplenish(String from, String to) {
    return 'Решта за $from – $to';
  }

  @override
  String get reserveReplenishOther => 'Решта закритого періоду';

  @override
  String get reserveConsume => 'Понад суму на період';

  @override
  String get reserveCorrection => 'Поправка закритого періоду';

  @override
  String planUndoFrom(String date) {
    return 'Діє з $date';
  }

  @override
  String get savingsNoAccount =>
      'Скарбничкам і подушці потрібен ощадний рахунок';

  @override
  String get savingsNoAccountText =>
      'Гроші на них лежать там, окремо від повсякденних.';

  @override
  String get savingsCreateAccount => 'Створити рахунок';

  @override
  String get savingsNoPots => 'Скарбничок поки немає';

  @override
  String get savingsNoPotsText =>
      'Відкладайте на щось до певної дати або якнайшвидше. Подушка потрібна для того, чого не можна запланувати.';

  @override
  String get savingsAdd => 'Додати скарбничку';

  @override
  String get savingsCushionSetUp => 'Налаштувати подушку безпеки';

  @override
  String get savingsCushion => 'Подушка безпеки';

  @override
  String get savingsTotal => 'Відкладено';

  @override
  String savingsTotalOn(String amount, String account) {
    return '$account: $amount';
  }

  @override
  String savingsOf(String size) {
    return 'з $size';
  }

  @override
  String get savingsBuilding => 'накопичується';

  @override
  String get savingsNotOnTrack => 'не встигає';

  @override
  String get savingsReached => 'накопичено';

  @override
  String get savingsDeadline => 'термін минув';

  @override
  String get savingsFull => 'повна';

  @override
  String get savingsRecovering => 'відновлюється';

  @override
  String savingsThisPeriod(String amount) {
    return '$amount у цьому періоді';
  }

  @override
  String get savingsNotYet => 'ще не відкладено';

  @override
  String get savingsDone => 'відкладено';

  @override
  String savingsLeft(String amount) {
    return 'залишилося відкласти $amount';
  }

  @override
  String savingsNeededBy(String date) {
    return 'Потрібно до $date';
  }

  @override
  String savingsReachedOn(String dates) {
    return 'Накопичиться: $dates';
  }

  @override
  String savingsFullOn(String dates) {
    return 'Заповниться: $dates';
  }

  @override
  String savingsDateBoth(String date) {
    return '$date, і за обережного доходу теж';
  }

  @override
  String savingsDatesApart(String usual, String cautious) {
    return '$usual, за обережного доходу $cautious';
  }

  @override
  String get savingsFar => 'не раніше ніж через 12 виплат';

  @override
  String get savingsOffline =>
      'Скарбнички можна змінювати лише за наявності з’єднання із сервером.';

  @override
  String potByDate(String date) {
    return 'До $date';
  }

  @override
  String get potAsap => 'Якнайшвидше';

  @override
  String get potAccumulated => 'Накопичено';

  @override
  String potOnTrack(String date) {
    return 'Встигає до $date';
  }

  @override
  String potNotOnTrack(String date) {
    return 'Не встигає до $date';
  }

  @override
  String potShortfall(String left, String date, String amount) {
    return 'За обережного доходу з виплати $date на цю скарбничку залишиться $left, а потрібно $amount.';
  }

  @override
  String get potNoPayout => 'До цієї дати немає жодної виплати.';

  @override
  String get potMoveDate => 'Перенести дату';

  @override
  String get potReduce => 'Зменшити суму';

  @override
  String get potReached => 'Скарбничка повна';

  @override
  String get potReachedText => 'Внески зупинено. Гроші чекають на покупку.';

  @override
  String potDeadline(String amount, String size) {
    return 'Термін минув, накопичено $amount з $size';
  }

  @override
  String get potDeadlineText =>
      'Внески дорівнюють 0, поки ви не вирішите, що далі.';

  @override
  String get potNewDate => 'Призначити нову дату';

  @override
  String get potGoOn => 'Відкладати далі якнайшвидше';

  @override
  String get cushionFull => 'Подушка повна';

  @override
  String get cushionFullText => 'Внески тривають, вона росте без обмежень.';

  @override
  String get potPeriod => 'У цьому періоді';

  @override
  String potPeriodState(String amount, String state) {
    return '$amount, $state';
  }

  @override
  String get potStartsLater => 'з наступної виплати';

  @override
  String get potPayoutsLeft => 'Залишилося виплат';

  @override
  String get potReachedOn => 'Накопичиться';

  @override
  String get cushionFullOn => 'Заповниться';

  @override
  String get potRecord => 'Записати переказ';

  @override
  String get potRecordHint =>
      'Спочатку перекажіть гроші в банку, потім запишіть переказ тут.';

  @override
  String get potEdit => 'Змінити';

  @override
  String get potGone => 'Цієї скарбнички більше немає в плані';

  @override
  String get potHistoryEmpty => 'Поки нічого не відкладено.';

  @override
  String potTransferFrom(String account) {
    return 'Переказ із рахунку $account';
  }

  @override
  String get potTransfer => 'Переказ';

  @override
  String get potOpeningAmount => 'Початкова сума';

  @override
  String get potChangeSplit => 'Змінити, куди відкладено';

  @override
  String potChangeSplitOf(String date) {
    return 'Змінити, куди відкладено, $date';
  }

  @override
  String get potNew => 'Нова скарбничка';

  @override
  String get potEditTitle => 'Змінити скарбничку';

  @override
  String get cushionEditTitle => 'Змінити подушку';

  @override
  String get potAmount => 'Скільки потрібно';

  @override
  String get potKind => 'Як відкладати';

  @override
  String get potKindDate => 'До дати';

  @override
  String get potDate => 'Потрібно до';

  @override
  String get potDateMissing => 'Виберіть дату.';

  @override
  String get potDatePassed =>
      'Ця дата вже минула. Виберіть дату в майбутньому.';

  @override
  String get potEach => 'З кожної виплати';

  @override
  String get potEachMissing => 'Введіть, скільки відкладати з кожної виплати.';

  @override
  String get potOpening => 'Уже відкладено';

  @override
  String get potOpeningHint =>
      'Скільки на цьому рахунку вже лежить для неї. «Можна витратити» від цього не змінюється. Щоб виправити, видаліть і додайте заново: це можна, поки її не змінювали, не було переказів і не почався новий період.';

  @override
  String get potOpeningRefused =>
      'На цьому рахунку немає стільки вільних грошей.';

  @override
  String get potAddIt => 'Додати скарбничку до плану';

  @override
  String get cushionWhat => 'На те, чого не можна запланувати';

  @override
  String get cushionSize => 'Розмір';

  @override
  String get cushionSave => 'Зберегти подушку';

  @override
  String cushionHint(String amount) {
    return 'Три періоди за вашим планом: $amount';
  }

  @override
  String get cushionHintText =>
      'Обов’язкові платежі, повсякденні витрати, люди й непередбачене.';

  @override
  String get cushionUse => 'Взяти як розмір';

  @override
  String get cushionEachHint => 'Внески тривають і після заповнення.';

  @override
  String potEffect(String amount) {
    return '$amount з кожної виплати';
  }

  @override
  String potEffectWas(String amount, String was) {
    return '$amount з кожної виплати замість $was';
  }

  @override
  String get potEffectNow =>
      'Перший внесок відніметься від «можна витратити» вже зараз.';

  @override
  String get potEffectLater => 'Перший внесок буде з наступної виплати.';

  @override
  String potEffectReached(String date) {
    return 'Накопичиться: $date';
  }

  @override
  String cushionEffectFull(String date) {
    return 'Заповниться: $date';
  }

  @override
  String get potEffectIf => 'Якщо кожної виплати на це вистачить.';

  @override
  String get splitTitle => 'Куди відкладено?';

  @override
  String splitTo(String account) {
    return 'Переказ на рахунок $account';
  }

  @override
  String splitToAlone(String account) {
    return 'На рахунок $account';
  }

  @override
  String get splitMoved => 'Переказано в накопичення';

  @override
  String get splitAside => 'Відкладено';

  @override
  String splitFrom(String account, String date) {
    return 'З рахунку $account, $date';
  }

  @override
  String splitNotYet(String amount) {
    return 'ще не відкладено $amount';
  }

  @override
  String get splitLeft => 'Залишилося розподілити';

  @override
  String splitMissing(String amount) {
    return 'Розподіліть ще $amount.';
  }

  @override
  String splitOver(String amount) {
    return 'Це на $amount більше, ніж є.';
  }

  @override
  String get splitPlain => 'Просто переказ, не в скарбнички';

  @override
  String get splitSaved => 'Переказ збережено';

  @override
  String get splitSavedAlone => 'Збережено';

  @override
  String get splitUnconfirmed =>
      'Можливо, це вже збережено. Повторіть, щоб дізнатися: двічі це не збережеться.';

  @override
  String get entryTransfer => 'Переказ';

  @override
  String get entryFrom => 'З рахунку';

  @override
  String get entryTo => 'На рахунок';

  @override
  String get entryTransferSave => 'Зберегти переказ';

  @override
  String get entrySameAccount => 'Виберіть два різні рахунки.';

  @override
  String get entryOneAccount =>
      'Спочатку додайте ще один рахунок: для переказу потрібні два.';

  @override
  String get entryTransferNote =>
      'Vektor не переказує гроші: запишіть те, що вже переказали в банку.';

  @override
  String get entryTransferOnline =>
      'Для переказу потрібне з’єднання із сервером.';

  @override
  String feedNotYet(String name) {
    return '$name: ще не відкладено';
  }

  @override
  String feedNotOnTrack(String name) {
    return '$name: не встигає до терміну';
  }

  @override
  String get feedOpenPot => 'Відкрити скарбничку';

  @override
  String feedAboveBalance(String amount) {
    return 'Відкладено більше, ніж є на рахунку: $amount';
  }

  @override
  String feedAboveBalanceText(String account) {
    return '$account: введіть залишок або запишіть переказ на цей рахунок. Якщо гроші витрачено зі скарбнички, запишіть покупку в цій скарбничці.';
  }

  @override
  String payoutGoalReached(String name) {
    return '$name: накопичено';
  }

  @override
  String get payoutCushionFull => 'Подушка повна';

  @override
  String payoutAccumulated(String amount) {
    return '$amount після цієї виплати';
  }

  @override
  String get transactionToSavings => 'відкладено';

  @override
  String get planUndoHasMoney =>
      'План змінили на іншому пристрої, почався новий період, або в ній уже є гроші.';

  @override
  String get savingsUnnamed => 'Скарбничка';

  @override
  String get originAsk => 'Звідки гроші?';

  @override
  String get originOwn => 'Переказ зі свого рахунку';

  @override
  String get originOwnHint => 'Зарахується як внесок цього періоду.';

  @override
  String get originOutside => 'Гроші ззовні';

  @override
  String get originOutsideHint =>
      'Це не замінює внесок із виплати: він залишається, поки ціль не досягнуто.';

  @override
  String get originMissing => 'Вкажіть, звідки гроші.';

  @override
  String get originRow => 'Звідки гроші';

  @override
  String get originUnsaid => 'не вказано';

  @override
  String get originRowOwn => 'свій рахунок';

  @override
  String get originRowOutside => 'ззовні';

  @override
  String get originSay => 'Вказати';

  @override
  String get originChange => 'Змінити джерело';

  @override
  String reviewDoneSetAside(String amount, String name) {
    return '$amount: відкладено, $name';
  }

  @override
  String get transactionOutside => 'гроші ззовні';

  @override
  String get transactionToSavingsOwn => 'відкладено, зі свого рахунку';

  @override
  String get transactionToSavingsOutside => 'відкладено, гроші ззовні';

  @override
  String get splitOpen => 'Відкрити операцію';

  @override
  String planPotBy(String date) {
    return 'до $date';
  }

  @override
  String planPotAsap(String amount) {
    return 'якнайшвидше, $amount з кожної виплати';
  }

  @override
  String get potReachedNew => 'Внески не потрібні.';

  @override
  String get potDelete => 'Видалити скарбничку';

  @override
  String get cushionDelete => 'Видалити подушку';

  @override
  String get potOpeningFix =>
      'Щоб виправити початкову суму, видаліть і додайте заново. Це можна, поки її не змінювали, не було переказів і не почався новий період.';

  @override
  String get potLeaveWarning => 'Можливо, уже додано';

  @override
  String get transferLeaveWarning => 'Можливо, переказ уже збережено';

  @override
  String get transferLeaveWarningText =>
      'Перевірте історію рахунку, коли з’явиться з’єднання.';

  @override
  String get potDeleteTitle => 'Видалити скарбничку?';

  @override
  String get cushionDeleteTitle => 'Видалити подушку?';

  @override
  String get potDeleteText => 'Зникне з плану. В історії плану це залишиться.';

  @override
  String potDeleteMoney(String amount) {
    return '$amount залишаться на рахунку й більше не вважатимуться відкладеними.';
  }

  @override
  String get potDeleted => 'Скарбничку видалено';

  @override
  String get cushionDeleted => 'Подушку видалено';

  @override
  String get potDeleteChanged =>
      'Щоб видалити, спочатку скасуйте зміни в історії плану.';

  @override
  String get rules => 'Правила переказів';

  @override
  String rulesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count правила',
      many: '$count правил',
      few: '$count правила',
      one: '$count правило',
      zero: 'Правил поки немає',
    );
    return '$_temp0';
  }

  @override
  String get rulesNote =>
      'Новий переказ рівно на цю суму відкладається без запитань.';

  @override
  String get rulesEmptyText =>
      'Якщо ви завжди переказуєте в накопичення ту саму суму, правило відкладе її без розбору.';

  @override
  String get ruleAdd => 'Додати правило';

  @override
  String ruleSpoken(String amount, String name) {
    return '$name: $amount';
  }

  @override
  String ruleRoute(String from, String to) {
    return 'З рахунку «$from» на «$to»';
  }

  @override
  String ruleRouteAny(String to) {
    return 'З будь-якого рахунку на «$to»';
  }

  @override
  String get ruleNew => 'Нове правило';

  @override
  String get ruleTitle => 'Правило';

  @override
  String get ruleAmount => 'Точна сума';

  @override
  String get ruleAmountMissing => 'Введіть суму.';

  @override
  String get ruleFrom => 'З рахунку, якщо хочете';

  @override
  String get ruleAnyAccount => 'Будь-який рахунок';

  @override
  String get ruleFor => 'Куди відкласти';

  @override
  String get ruleTargetMissing => 'Виберіть, куди відкласти.';

  @override
  String get ruleNoPots => 'На цьому рахунку поки немає на що відкладати.';

  @override
  String get ruleOnlyNew =>
      'Правило діє лише на нові операції. Те, що вже записано, не зміниться.';

  @override
  String ruleTaken(String name) {
    return 'Із цією сумою і цими рахунками вже є правило: $name.';
  }

  @override
  String get ruleSimilar => 'Є схоже правило';

  @override
  String ruleSimilarText(String route, String name) {
    return '$route: $name. Якщо підходять обидва, спрацює те, де вказано рахунок, з якого йдуть гроші.';
  }

  @override
  String get ruleSaved => 'Правило збережено';

  @override
  String get ruleLeaveWarning => 'Можливо, правило вже додано';

  @override
  String get ruleIdle => 'Це правило не діє';

  @override
  String get ruleIdleTarget =>
      'Те, на що воно відкладає, видалено або тепер на іншому рахунку.';

  @override
  String get ruleIdleAccount => 'Його рахунок видалено або він в архіві.';

  @override
  String get ruleChange => 'Змінити';

  @override
  String get ruleDelete => 'Видалити правило';

  @override
  String get ruleDeleteTitle => 'Видалити правило?';

  @override
  String get ruleDeleteText =>
      'Те, що воно вже відклало, залишиться. Нових переказів воно не відкладатиме.';

  @override
  String get ruleDeleted => 'Правило видалено';

  @override
  String get ruleGone => 'Правило не зберегти';

  @override
  String get ruleGoneText =>
      'Правило, його рахунок або те, на що воно відкладає, видалили на іншому пристрої.';

  @override
  String get byRule => 'Відкладено за правилом';

  @override
  String get byRuleUndo => 'Скасувати призначення';

  @override
  String byRuleUndoOf(String rule) {
    return 'Скасувати призначення: $rule';
  }

  @override
  String byRuleUndone(String amount) {
    return '$amount більше не відкладено';
  }

  @override
  String get byRuleNowReview => 'Скажіть у розділі «Розбір», що це було.';

  @override
  String get byRuleNowTransfer =>
      'Тепер це просто переказ між вашими рахунками, нічого не витрачено.';

  @override
  String get byRuleNowSpent => 'Тепер це повсякденна витрата.';

  @override
  String get byRuleNowCame => 'Тепер це звичайне надходження.';

  @override
  String get transferDeleteRule => 'Для цієї суми є правило переказу';

  @override
  String get transferDeleteRuleText =>
      'Коли додаватимете заново, залиште для витрати «Повсякденне». Інакше правило знову об’єднає їх у переказ.';

  @override
  String get transferDeleteRuleOpen => 'Відкрити правила';

  @override
  String accountInUseRules(String rules) {
    return 'Спочатку видаліть у розділі «Скарбнички» правила переказів: $rules.';
  }

  @override
  String accountInUseRule(String amount, String name) {
    return '$amount ($name)';
  }

  @override
  String get priorities => 'Порядок пріоритетів';

  @override
  String get prioritiesText => 'Що урізати останнім, якщо виплати не вистачає';

  @override
  String get prioritiesNote => 'Перетягніть рядок або натисніть стрілку.';

  @override
  String priorityUp(String name) {
    return '$name: вище';
  }

  @override
  String priorityDown(String name) {
    return '$name: нижче';
  }

  @override
  String priorityPlace(String name, int place, int count) {
    return '$name: місце $place з $count';
  }

  @override
  String get priorityByDate => 'за датою';

  @override
  String get prioritiesSave => 'Зберегти порядок';

  @override
  String get prioritiesSaved => 'Порядок збережено';

  @override
  String get prioritiesChanged => 'Порядок змінили на іншому пристрої';

  @override
  String get prioritiesTheirs => 'Взяти той порядок';

  @override
  String get prioritiesMine => 'Залишити мій';

  @override
  String get prioritiesChoose => 'Спочатку виберіть, який порядок залишиться.';

  @override
  String get prioritiesRace =>
      'Інший пристрій щойно зберіг порядок. Він зараз з’явиться тут.';

  @override
  String get ruleAmountTaken =>
      'Із цією сумою і цими рахунками вже є інше правило.';

  @override
  String get payoutConfirm => 'Підтвердити виплату';

  @override
  String get payoutReceived => 'Надійшло';

  @override
  String payoutExpected(String amount) {
    return 'Очікувалося: $amount';
  }

  @override
  String get payoutInflow => 'Яка це операція';

  @override
  String get payoutInflowNone =>
      'Відповідного надходження в записах поки немає. Підтвердити можна й без нього. Залишок зміниться, лише коли буде записано саме надходження.';

  @override
  String get payoutInflowNotChosen =>
      'Виберіть операцію, якщо вона вже є в записах. Підтвердити можна й без неї.';

  @override
  String get payoutInflowDiffers =>
      'У цієї операції інша сума. Залишок рахується за операцією.';

  @override
  String get payoutInflowRemove => 'Це не вона';

  @override
  String get payoutArrived => 'Коли надійшла';

  @override
  String get payoutArrivedHint => 'З цього дня почнеться новий період.';

  @override
  String get payoutArrivedFuture => 'Цей день ще не настав.';

  @override
  String get payoutArrivedMissing => 'Виберіть сьогодні або раніший день.';

  @override
  String get payoutNone => 'Виплати не буде';

  @override
  String get payoutNoneTitle => 'Виплата запишеться як 0';

  @override
  String payoutNoneText(String date) {
    return 'Цей період закриється, з $date почнеться новий. Якщо гроші надійдуть пізніше, застосунок запитає, чи це не та виплата.';
  }

  @override
  String get payoutNoneContinue => 'Продовжити без виплати';

  @override
  String get payoutNoneBack => 'Гроші надійшли';

  @override
  String payoutDays(String from, String to) {
    return '$from – $to';
  }

  @override
  String get payoutClose => 'Закрити період';

  @override
  String get payoutCloseNote =>
      'Що залишиться без відповіді, буде «не позначено» і нікуди не перенесеться.';

  @override
  String get payoutMarkOutside => 'Сплачено поза записами';

  @override
  String get payoutMarkHappened => 'Було, але поза записами';

  @override
  String get payoutMarkSkipped => 'Пропущено';

  @override
  String get payoutMarkCarried => 'Перенести в новий період';

  @override
  String get payoutTransferDone => 'Переказ був: записати';

  @override
  String payoutTransferHint(String date) {
    return 'Дата переказу — напередодні $date';
  }

  @override
  String get payoutCatchUp => 'Наступні внески надолужать це самі.';

  @override
  String get payoutNotSet => 'Не відкладено';

  @override
  String payoutNotSetBy(String date) {
    return 'Не відкладено, до $date';
  }

  @override
  String payoutToReserve(String amount) {
    return '$amount піде в резерв';
  }

  @override
  String get payoutToReserveText =>
      'Невитрачена частина «для людей і на непередбачене».';

  @override
  String get payoutAllMarked => 'Усе позначено';

  @override
  String get payoutAllMarkedText => 'Щодо цього періоду вирішувати нічого.';

  @override
  String get payoutListChanged => 'Список змінився';

  @override
  String get payoutListChangedText =>
      'Щось уже позначили, виплату ще не підтверджено. Решту відповідей збережено: перевірте їх і продовжте.';

  @override
  String get payoutShareOut => 'Розподілити виплату';

  @override
  String payoutPeriodFrom(String date) {
    return 'Період з $date';
  }

  @override
  String get payoutYouReceived => 'Ви отримали';

  @override
  String get payoutFits => 'На все вистачає';

  @override
  String get payoutFitsText => 'Виплата покриває весь план періоду.';

  @override
  String payoutPlanNeeds(String amount) {
    return 'За планом потрібно $amount.';
  }

  @override
  String get payoutCutText =>
      'Частину сум можна зменшити цього разу, з кінця ваших пріоритетів. Сам план не зміниться.';

  @override
  String get payoutNoCutText =>
      'Урізати тут нічого. Платежів застосунок не урізає: змінити їхні суми можна в розділі «Обов’язкові платежі».';

  @override
  String payoutStillShort(String amount) {
    return 'Навіть із ними забракне ще $amount. Платежів застосунок не урізає: змінити їхні суми можна в розділі «Обов’язкові платежі».';
  }

  @override
  String payoutOffered(String amount) {
    return 'можна $amount';
  }

  @override
  String payoutLeft(String amount) {
    return '$amount не розподілено';
  }

  @override
  String get payoutLeftText =>
      'Це входить у «можна витратити». Можна й відкласти, лише в цьому періоді.';

  @override
  String get payoutPart => 'Відкласти лише частину';

  @override
  String get payoutWhole => 'Відкласти все';

  @override
  String get payoutPartAmount => 'Скільки відкласти';

  @override
  String payoutPartHint(String amount) {
    return 'Не більше ніж $amount.';
  }

  @override
  String get payoutPartMissing => 'Введіть, скільки відкласти.';

  @override
  String payoutAddConfirm(String amount, String name) {
    return 'Додати $amount до «$name» і підтвердити';
  }

  @override
  String get payoutLeaveConfirm => 'Залишити на витрати й підтвердити';

  @override
  String get payoutCutConfirm => 'Урізати й підтвердити';

  @override
  String get payoutNoCuts => 'Підтвердити без урізань';

  @override
  String get payoutEditHint =>
      'Натисніть на суму, щоб змінити її лише на цей період.';

  @override
  String get payoutItemOnly => 'Лише на цей період, план не зміниться';

  @override
  String get payoutItemUse => 'Взяти цю суму';

  @override
  String get payoutItemMissing => 'Введіть суму, можна 0.';

  @override
  String payoutItemPlanned(String amount) {
    return 'Як у плані: $amount';
  }

  @override
  String payoutItemPlannedHint(String amount) {
    return 'У плані $amount';
  }

  @override
  String get payoutNoForecast => 'Новий план порахується після підтвердження';

  @override
  String get payoutNoForecastText =>
      'Без очікуваного доходу застосунок не може заздалегідь порівняти виплату з планом.';

  @override
  String get payoutConfirmed => 'Виплату підтверджено';

  @override
  String payoutUnconfirmed(String action) {
    return 'Можливо, її вже підтверджено. «Повторити» надішле те саме, «$action», і двічі вона не підтвердиться.';
  }

  @override
  String get payoutLeaveWarning => 'Можливо, виплату вже підтверджено';

  @override
  String get payoutLeaveWarningText =>
      'Подивіться в стрічці, коли буде з’єднання.';

  @override
  String get payoutAnswersLost => 'Відповіді не збережуться';

  @override
  String get payoutAnswersLostText =>
      'Виплату ще не підтверджено. Почати заново можна зі стрічки.';

  @override
  String get payoutElsewhere => 'Цю виплату вже підтвердили на іншому пристрої';

  @override
  String get payoutNoneElsewhere =>
      'На іншому пристрої позначили, що виплати не було';

  @override
  String payoutElsewhereNone(String date) {
    return 'Виплата 0, з $date триває новий період.';
  }

  @override
  String payoutElsewhereAmount(String amount, String date) {
    return 'Виплата $amount, з $date триває новий період.';
  }

  @override
  String get payoutElsewhereText =>
      'Те, що ви вибрали тут, не збережено. Суму можна виправити на сторінці виплати.';

  @override
  String get payoutOpen => 'Відкрити виплату';

  @override
  String get payoutOffline =>
      'Заповнити можна вже зараз. Щоб підтвердити, потрібне з’єднання.';

  @override
  String get payoutRefused => 'Ця виплата тим часом змінилася';

  @override
  String get payoutRefusedText =>
      'Нічого не підтверджено. Поверніться й перевірте суму та день або відкрийте виплату зі стрічки заново.';

  @override
  String get payoutMoved => 'Ця виплата більше не чекає на підтвердження';

  @override
  String get payoutMovedText =>
      'День виплати змінили. Наступна виплата є в стрічці.';

  @override
  String get payoutInflowUsed => 'Ця операція не може бути виплатою';

  @override
  String get payoutInflowUsedText =>
      'Її тим часом змінили або віднесли до іншого. Виберіть іншу або продовжте без неї.';

  @override
  String get payoutSurplusChanged => 'Вільна сума стала меншою';

  @override
  String get payoutSurplusChangedText =>
      'Нічого не підтверджено. Відкладіть менше або залиште на витрати.';

  @override
  String get payoutWaits => 'Виплата чекає на підтвердження';

  @override
  String get payoutIsThis => 'Це виплата?';

  @override
  String get payoutWaitsToday => 'Сьогодні день виплати.';

  @override
  String payoutWaitsSince(String date) {
    return 'День виплати $date вже минув.';
  }

  @override
  String payoutWaitsOn(String date) {
    return 'День виплати $date ще попереду.';
  }

  @override
  String get payoutWaitsText => 'Підтвердьте, коли гроші надійдуть.';

  @override
  String get payoutThis => 'Виплата цього періоду';

  @override
  String get payoutThisNone => 'У цьому періоді виплати ще не було';

  @override
  String get payoutThisNoneText =>
      'Вона з’явиться тут, коли ви її підтвердите.';

  @override
  String get payoutWasNone => 'Виплати не було';

  @override
  String get payoutCorrections => 'Що виправлено';

  @override
  String get payoutCorrect => 'Виправити суму';

  @override
  String get payoutReplace => 'Замінити операцію';

  @override
  String get payoutLink => 'Прив’язати операцію';

  @override
  String get payoutLinkAction => 'Прив’язати цю операцію';

  @override
  String get payoutNoInflow =>
      'Операцію не прив’язано. Залишок зміниться, лише коли буде записано надходження.';

  @override
  String get payoutInflowMissing => 'На цьому пристрої операції ще немає.';

  @override
  String get payoutCutAccept => 'Урізати';

  @override
  String payoutAdd(String amount, String name) {
    return 'Додати $amount до «$name»';
  }

  @override
  String get payoutCutSaved => 'Урізання збережено, лише на цей період';

  @override
  String payoutAdded(String amount, String name) {
    return 'Перекажіть $amount у «$name»';
  }

  @override
  String get payoutCutsUndone => 'Урізання скасовано';

  @override
  String get payoutChangeLeave => 'Можливо, зміну вже збережено';

  @override
  String get payoutSameMissing => 'Введіть іншу суму.';

  @override
  String payoutWas(String amount) {
    return 'Було $amount';
  }

  @override
  String payoutAfterShort(String amount) {
    return 'Після цього забракне $amount';
  }

  @override
  String payoutAfterLeft(String amount) {
    return 'Після цього $amount не розподілено';
  }

  @override
  String get payoutAfterText =>
      'Розподіл сам не зміниться: вирішіть на сторінці виплати.';

  @override
  String get payoutCorrectNote =>
      'Змінюється лише сума виплати, від неї рахується план. Операція і залишок на рахунку залишаться як є.';

  @override
  String get payoutCutsBack =>
      'Якщо ви урізали суми, бо виплати не було, вони повернуться. Те, що ви змінювали пізніше, залишиться.';

  @override
  String get payoutCorrected => 'Виплату виправлено';

  @override
  String get payoutReplaced => 'Операцію прив’язано';

  @override
  String get payoutNoOther => 'Інших надходжень немає';

  @override
  String get payoutNoOtherText =>
      'Спочатку запишіть надходження, потім виберіть його тут.';

  @override
  String get payoutChooseMissing => 'Виберіть операцію.';

  @override
  String get payoutLinked => 'прив’язана зараз';

  @override
  String get payoutAmountDiffers => 'Сума інша';

  @override
  String payoutAmountDiffersText(String became, String was) {
    return 'Виплата становитиме $became замість $was. Напишіть чому.';
  }

  @override
  String get payoutDelayedAsk => 'Це затримана виплата?';

  @override
  String get payoutDelayedAnswer => 'Відповісти';

  @override
  String get payoutDelayedYes => 'Так, це та виплата';

  @override
  String payoutDelayedYesText(String amount) {
    return 'Виплата цього періоду становитиме $amount замість 0.';
  }

  @override
  String get payoutDelayedNo => 'Ні, інше надходження';

  @override
  String get payoutDelayedNoText =>
      'Виплата залишиться 0. Гроші ввійдуть у «можна витратити».';

  @override
  String get payoutDelayedOther => 'Тепер це інше надходження';

  @override
  String get closedPeriods => 'Закриті періоди';

  @override
  String get closedPeriodsText => 'Що очікувалося і що надійшло';

  @override
  String get closedNone => 'Закритих періодів поки немає';

  @override
  String get closedNoneText =>
      'Період закривається, коли ви підтверджуєте наступну виплату.';

  @override
  String get closedInitial => 'Початковий період, прогнозу немає';

  @override
  String get closedNoForecast => 'Перша виплата, прогнозу немає';

  @override
  String closedForecast(String amount) {
    return 'Прогноз: $amount';
  }

  @override
  String closedUntil(String date) {
    return 'Закритий період, до $date включно';
  }

  @override
  String get closedHow => 'Як минуло';

  @override
  String get closedPaid => 'сплачено';

  @override
  String get closedOutside => 'сплачено поза записами';

  @override
  String get closedHappened => 'було поза записами';

  @override
  String get closedSkipped => 'пропущено';

  @override
  String get closedCarried => 'перенесено в наступний період';

  @override
  String get closedNotMarked => 'не позначено';

  @override
  String closedSpent(String amount) {
    return 'витрачено $amount';
  }

  @override
  String get closedSet => 'відкладено';

  @override
  String closedSetPart(String amount) {
    return 'відкладено $amount';
  }

  @override
  String get closedNotSet => 'не відкладено';

  @override
  String closedOf(String spent, String planned) {
    return '$spent з $planned';
  }

  @override
  String get closedToReserve => 'Пішло в резерв';

  @override
  String get closedFromReserve => 'Взято з резерву';

  @override
  String get closedSpentNote => 'Витрати пораховано за записаними операціями.';

  @override
  String get closedFinal => 'Закритий період виправити вже не можна.';

  @override
  String get closedNote => 'Пізніші зміни плану цю сторінку не змінюють.';

  @override
  String get scopeWhat => 'Що змінити?';

  @override
  String get inPlan => 'У плані';

  @override
  String scopeOnly(String date) {
    return 'Лише $date';
  }

  @override
  String get scopeShow => 'Подивитися';

  @override
  String eventMovedNow(String date) {
    return 'Цього разу перенесено на $date';
  }

  @override
  String get eventSkippedNow => 'Цього разу пропущено';

  @override
  String oneOffBackToPlan(String amount) {
    return 'Повернути як у плані: $amount';
  }

  @override
  String get potSkipped => 'пропущено';

  @override
  String get breakdownNotSubtracted => 'У цьому періоді не віднімається';

  @override
  String get oneOffPeriodOnly => 'Лише цей період';

  @override
  String get oneOffTimeOnly => 'Лише цього разу';

  @override
  String oneOffFor(String from, String to) {
    return 'Лише на $from – $to';
  }

  @override
  String get oneOffUntilPayout => 'Лише поки не надійде наступна виплата';

  @override
  String get oneOffPeriod => 'У цьому періоді';

  @override
  String get oneOffTime => 'Цього разу';

  @override
  String get oneOffMove => 'Перенести';

  @override
  String get oneOffSkip => 'Пропустити';

  @override
  String get oneOffAmount => 'Інша сума';

  @override
  String get oneOffNewDay => 'Новий день';

  @override
  String get oneOffReason => 'Причина, якщо хочете';

  @override
  String get oneOffMoveEvent => 'Перенести подію';

  @override
  String get oneOffSkipPot => 'Пропустити внесок';

  @override
  String get oneOffSkipThis => 'Пропустити цього разу';

  @override
  String oneOffMovesTo(String date) {
    return 'Перейде в період з $date';
  }

  @override
  String get oneOffMovesLater => 'Перейде в пізніший період';

  @override
  String get oneOffStays => 'Залишиться в цьому періоді';

  @override
  String get oneOffYears => 'План на наступні роки не зміниться.';

  @override
  String get oneOffPlan => 'План не зміниться';

  @override
  String get oneOffNothing => 'У цьому періоді на це нічого не закладено';

  @override
  String oneOffAgainFrom(String date, String amount) {
    return 'З $date знову як у плані: $amount.';
  }

  @override
  String oneOffAgain(String amount) {
    return 'Після наступної виплати знову як у плані: $amount.';
  }

  @override
  String get oneOffNextPayments => 'Наступні платежі залишаться як у плані.';

  @override
  String get oneOffNextContributions =>
      'Наступні внески залишаться як у плані.';

  @override
  String get oneOffGoalLater => 'Можливо, цілі буде досягнуто пізніше.';

  @override
  String get oneOffCatchUp =>
      'Наступні внески стануть більшими, щоб встигнути до терміну.';

  @override
  String get oneOffLighter => 'Наступні внески стануть меншими.';

  @override
  String oneOffDeposited(String amount) {
    return 'Уже відкладено $amount, це залишиться.';
  }

  @override
  String oneOffTooMuch(String amount) {
    return 'На $amount більше, ніж залишилося від виплати';
  }

  @override
  String get oneOffTooMuchText => 'Тоді на витрати залишиться менше.';

  @override
  String get oneOffNowSkipped => 'У цьому періоді пропущено';

  @override
  String oneOffNowAmount(String amount, String planned) {
    return 'Зараз $amount, у плані $planned';
  }

  @override
  String oneOffMoved(String from, String to) {
    return 'Перенесено з $from на $to';
  }

  @override
  String oneOffBackTo(String date) {
    return 'Повернути на $date';
  }

  @override
  String get oneOffSaved => 'Збережено, лише на цей період';

  @override
  String get oneOffGone => 'Зараз це не можна змінити в цьому періоді';

  @override
  String get oneOffGoneText =>
      'Це вже сплачено чи пропущено або почався новий період. Поверніться й подивіться ще раз.';

  @override
  String get oneOffRowSkipped => 'у цьому періоді пропущено';

  @override
  String oneOffRowAmount(String amount) {
    return 'у цьому періоді $amount';
  }

  @override
  String oneOffRowMoved(String date) {
    return 'перенесено на $date';
  }

  @override
  String ruleAnyHint(String to) {
    return 'Спрацьовує, коли гроші видно на рахунку «$to». Вибирайте рахунок, лише якщо «$to» не надсилає сповіщень.';
  }

  @override
  String ruleFromAll(String from) {
    return 'Будь-яке списання рівно на цю суму з рахунку «$from» буде відкладено, навіть якщо це покупка';
  }

  @override
  String ruleFromWhen(String from, String to) {
    return 'Спрацьовує, щойно гроші пішли з рахунку «$from». Вибирайте його, лише якщо «$to» не надсилає сповіщень.';
  }

  @override
  String rulesIdle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count не діють',
      many: '$count не діють',
      few: '$count не діють',
      one: '$count не діє',
    );
    return '$_temp0';
  }

  @override
  String byRuleFrom(String moment, String account) {
    return '$moment, з рахунку «$account»';
  }

  @override
  String byRuleTo(String moment, String account) {
    return '$moment, на рахунок «$account»';
  }

  @override
  String get prioritiesCalm => 'Поки грошей вистачає, порядок нічого не змінює';

  @override
  String get prioritiesCut =>
      'Якщо виплати не вистачить, ми запропонуємо урізати суми з кінця списку, наприклад внески в скарбнички. Обов’язкові платежі не урізаються.';

  @override
  String prioritiesThere(String order) {
    return 'Там: $order';
  }

  @override
  String get spendTitle => 'Звідки взято гроші?';

  @override
  String spendAccumulated(String amount) {
    return 'накопичено $amount';
  }

  @override
  String get spendTargetMissing => 'Виберіть, звідки гроші.';

  @override
  String get spendReasonMissing =>
      'Напишіть, навіщо ви берете гроші з подушки.';

  @override
  String spendWithdraw(String amount) {
    return 'Зняти $amount';
  }

  @override
  String get spendStatus => 'Статус';

  @override
  String get spendFullLater =>
      'Після збереження ви побачите, коли вона знову буде повною.';

  @override
  String spendAbove(String amount) {
    return 'У скарбничці залишиться 0, $amount стане великою витратою';
  }

  @override
  String spendAboveCushion(String amount) {
    return 'У подушці залишиться 0, $amount стане великою витратою';
  }

  @override
  String spendLate(String date, String taken, String amount) {
    return 'На $date звідти можна взяти лише $taken, $amount стане великою витратою';
  }

  @override
  String get spendLeaveWarning => 'Можливо, витрату вже збережено';

  @override
  String get spendSaved => 'Витрату збережено';

  @override
  String get withdrawalCancel => 'Скасувати зняття';

  @override
  String get withdrawalCancelTitle => 'Скасувати зняття?';

  @override
  String get withdrawalCancelText =>
      'Операція повернеться в розбір. Скасування залишиться в історії.';

  @override
  String get withdrawalCancelled => 'Зняття скасовано';

  @override
  String get withdrawalLeave => 'Залишити як є';

  @override
  String get spendUndo => 'Повернути гроші в скарбничку';

  @override
  String get spendUndoTitle => 'Повернути гроші в скарбничку?';

  @override
  String get spendUndone => 'Гроші знову в скарбничці';

  @override
  String potSpent(String amount) {
    return 'Витрачено за призначенням, $amount';
  }

  @override
  String get potSpentText => 'Внески на ту саму ціль тривають.';

  @override
  String get potSpentEvent => 'Витрачено за призначенням';

  @override
  String get potWithdrawal => 'Зняття';

  @override
  String get potBack => 'Гроші повернулися';

  @override
  String potRecovery(String date) {
    return 'Знову повна: $date, за підрахунком на той день';
  }

  @override
  String potRest(String amount) {
    return 'Ще $amount стало великою витратою';
  }

  @override
  String get potPurchase => 'Записати покупку';

  @override
  String get potTakeOut => 'Зняти гроші';

  @override
  String get transactionFromPot => 'зі скарбнички';

  @override
  String get transactionFromCushion => 'з подушки';

  @override
  String get spentFrom => 'Звідки';

  @override
  String get spentTaken => 'Взято звідти';

  @override
  String get spentRest => 'Велика витрата';

  @override
  String get spentReason => 'Причина';

  @override
  String get spentFull => 'Знову повна, за тодішнім підрахунком';

  @override
  String get spentChange => 'Змінити, звідки гроші';

  @override
  String get reviewSavedFor =>
      'Відкладали на це? Натисніть «Інше велике», потім візьміть гроші зі скарбнички.';

  @override
  String get reviewTakeSaved => 'Взяти з накопичень';

  @override
  String reviewDoneSaved(String amount, String name) {
    return '$amount: з накопичень, $name';
  }

  @override
  String get entryFromPot => 'Зі скарбнички або подушки';

  @override
  String get entryNotFromPot => 'Просто переказ, не зі скарбнички';

  @override
  String get entryPaidElsewhere => 'Платили з іншого рахунку?';

  @override
  String entryPaidElsewhereText(String account) {
    return 'Виберіть «Переказ»: гроші підуть із рахунку «$account» на той, з якого ви платили.';
  }

  @override
  String spendTransferNote(String account) {
    return 'Після цього можна буде записати саму покупку з рахунку «$account».';
  }

  @override
  String get paidWithTitle => 'З якого рахунку ви платили?';

  @override
  String paidWithSavings(String account) {
    return 'З рахунку накопичень «$account»';
  }

  @override
  String get paidWithSavingsNote => 'Гроші пішли прямо з нього.';

  @override
  String paidWithOther(String account) {
    return 'З іншого, наприклад «$account»';
  }

  @override
  String paidWithOtherNote(String account) {
    return 'Спочатку перекажіть на нього гроші з «$account» у банку.';
  }

  @override
  String get spendMoveFirst => 'Спочатку перекажіть гроші в банку';

  @override
  String get spendMoveFirstText =>
      'Vektor їх не переказує. Коли гроші будуть на рахунку, з якого ви платили, запишіть переказ тут.';

  @override
  String purchaseNextText(String account) {
    return 'Тепер запишіть саму покупку з рахунку «$account».';
  }

  @override
  String get purchaseSkip => 'Пропустити, її вже записано';

  @override
  String get entryLarge => 'Велике';

  @override
  String spendSavedFull(String date) {
    return 'Витрату збережено. Подушка знову буде повною: $date';
  }

  @override
  String get spentClosed => 'Цієї скарбнички більше немає в плані';

  @override
  String get potClose => 'Прибрати скарбничку в архів';

  @override
  String get potCloseTitle => 'Прибрати скарбничку в архів?';

  @override
  String get potCloseText =>
      'Внески припиняться і більше не відніматимуться від «можна витратити».';

  @override
  String get potCloseHistory =>
      'Операції залишаться в історії рахунку. Поки скарбничка в архіві, їх не можна скасувати, змінити або видалити. Після відновлення переказ у неї можна скасувати, лише коли в ній вистачає грошей.';

  @override
  String get potCloseRules =>
      'Правила переказу в неї не діють, поки вона в архіві.';

  @override
  String get potCloseLater =>
      'Пізніше її можна відновити: архів є в розділі «Скарбнички».';

  @override
  String get potCloseKeep => 'Відкладати далі';

  @override
  String get potClosed => 'Скарбничка в архіві';

  @override
  String potCloseSpent(String name) {
    return '«$name» тепер порожня.';
  }

  @override
  String get potSpentEmptyText =>
      'Внески на ту саму ціль тривають. Якщо вона більше не потрібна, приберіть скарбничку в архів.';

  @override
  String withdrawalTransferStays(String account) {
    return 'Переказ на рахунок «$account» залишиться';
  }

  @override
  String get withdrawalTransferStaysText =>
      'Гроші залишаються там. Якщо перекажете їх назад у банку, запишіть і цей переказ.';

  @override
  String get purchaseNotSaved => 'Переказ збережено, покупку не записано';

  @override
  String get purchaseLeave => 'Покупку не записано';

  @override
  String purchaseLeaveText(String account, String amount) {
    return 'Збережено лише переказ: на рахунку «$account» на $amount більше, ніж у банку.';
  }

  @override
  String get purchaseSkipNote =>
      'Тоді виберіть «Інше велике» в розділі «Розбір».';

  @override
  String cushionFullAgain(String date) {
    return 'Подушка знову буде повною: $date';
  }

  @override
  String get spentClosedText =>
      'Повернути в неї гроші не можна, тому операцію не можна змінити або видалити. Якщо скарбничка в архіві, спочатку відновіть її в розділі «Скарбнички».';

  @override
  String get potCloseGone => 'Ця скарбничка вже в архіві або видалена';

  @override
  String get templates => 'Шаблони';

  @override
  String get templatesText => 'Як читати сповіщення вашого банку';

  @override
  String get templatesSame => 'Одні й ті самі на всіх ваших пристроях';

  @override
  String get templatesNone => 'Шаблонів поки немає';

  @override
  String get templatesNoneText =>
      'Шаблон підказує застосунку, де в сповіщеннях вашого банку сума, магазин і залишок. Вставте одне з них, і Vektor зробить за ним шаблон.';

  @override
  String get templatesOffline =>
      'Шаблони можна змінювати лише за наявності з’єднання із сервером.';

  @override
  String get templateNoAccount =>
      'Рахунок вибирається в розділі «Сповіщення банків»';

  @override
  String get templateNew => 'Новий шаблон';

  @override
  String get templateImport => 'Завантажити з файлу';

  @override
  String get sampleTitle => 'Вставте сповіщення';

  @override
  String get sampleText =>
      'Скопіюйте текст сповіщення про покупку й вставте сюди. Vektor покаже, що зрозумів, перш ніж щось зберегти.';

  @override
  String get sampleAnother => 'Інший приклад';

  @override
  String get sampleAnotherText =>
      'Вставте зняття готівки, надходження або повернення коштів: один шаблон читає всі сповіщення банку.';

  @override
  String get sampleField => 'Текст сповіщення';

  @override
  String get samplePrivate => 'Текст залишається на цьому пристрої';

  @override
  String get samplePrivateText =>
      'Він не потрапляє ні на сервер, ні у файл. Зберігаються лише правила, зроблені за ним.';

  @override
  String get sampleUse => 'Взяти цей текст';

  @override
  String get sampleReading => 'Читаємо';

  @override
  String get sampleMissing => 'Вставте текст.';

  @override
  String get sampleTooLong =>
      'Це довше за сповіщення. Вставте лише його текст.';

  @override
  String get sampleThere => 'Цей текст уже є.';

  @override
  String get sampleRemove => 'Прибрати цей приклад';

  @override
  String get templateOf => 'Шаблон для сповіщень';

  @override
  String get templateForm => 'Форма';

  @override
  String get templateText => 'Текст';

  @override
  String get templateRecognized => 'Що розпізнано';

  @override
  String get templateShop => 'Магазин';

  @override
  String get templateBalance => 'Залишок';

  @override
  String get templateNotFound => 'не знайдено';

  @override
  String templateAvailable(String amount) {
    return '$amount, доступно';
  }

  @override
  String templatePosted(String amount) {
    return '$amount, проведено';
  }

  @override
  String get templateIsHold => 'Заблоковано: банк ще не провів операцію';

  @override
  String get unreadTitle => 'Не розпізнано';

  @override
  String get unreadSkipped =>
      'У тексті є слово з поля «Пропускати, якщо в тексті є», тому це не операція.';

  @override
  String get unreadTooLong =>
      'Текст довший за сповіщення. Вставте лише його текст.';

  @override
  String unreadNotDone(String word) {
    return '«$word» означає, що гроші не списано і не зараховано. Таке сповіщення операцією не стане.';
  }

  @override
  String get unreadNoAmount =>
      'Немає зрозумілої суми. Перевірте нижче, що стоїть прямо перед нею і відразу після неї, або вставте інше сповіщення.';

  @override
  String get unreadWords =>
      'Vektor не знає цих слів і не вгадує. Натисніть на слово і скажіть, що воно означає.';

  @override
  String get unreadNumbers =>
      'Є ще одне число, і незрозуміло, що воно означає. Таку операцію ви введете вручну.';

  @override
  String unreadCurrency(String currency) {
    return 'Сума не у валюті ваших рахунків ($currency).';
  }

  @override
  String get unreadSign =>
      'Незрозуміло, це витрата чи надходження. Якщо на це вказує якесь слово, натисніть на нього.';

  @override
  String get unreadSignNone =>
      'Незрозуміло, це витрата чи надходження. Таку операцію ви введете вручну.';

  @override
  String get unreadUnclear =>
      'Зрозуміло не все, а краще жодної суми, ніж неправильна. Таку операцію ви введете вручну.';

  @override
  String get unreadSlow =>
      'Правило працює надто довго. Спростіть його у вкладці «Текст».';

  @override
  String unreadShop(String name) {
    return '«$name» — назва магазину';
  }

  @override
  String wordTitle(String word) {
    return 'Що означає «$word»?';
  }

  @override
  String get wordNotName => 'Не для імен';

  @override
  String get wordNotNameText =>
      'Для імені людини, назви магазину чи вулиці виберіть першу відповідь: тоді слово не збережеться. З будь-якою іншою відповіддю воно збережеться на сервері разом із шаблоном.';

  @override
  String get wordAlways =>
      'Вибирайте лише те, що слово означає в кожному сповіщенні цього банку.';

  @override
  String get wordExpense => 'Гроші витрачено';

  @override
  String get wordIncome => 'Гроші надійшли';

  @override
  String get wordNothing => 'Нічого про гроші';

  @override
  String get wordsOwn => 'Ваші слова';

  @override
  String get wordsOwnText =>
      'Вони зберігаються на сервері разом із шаблоном, а у файл не потрапляють.';

  @override
  String wordRemove(String word) {
    return 'Прибрати «$word»';
  }

  @override
  String get shopMarkTitle => 'Це назва магазину?';

  @override
  String get shopMarkText =>
      'Vektor читатиме на цьому місці будь-яку назву, навіть написану малими літерами. Сама назва в шаблоні не зберігається.';

  @override
  String get shopMarkWarning => 'Відмову можна сприйняти як покупку';

  @override
  String get shopMarkWarningText =>
      'Якщо банк напише на цьому місці, що оплата не пройшла, словами, яких Vektor не знає, вона запишеться як покупка.';

  @override
  String get shopMarkUse => 'Читати як магазин';

  @override
  String get shopMarkCancel => 'Не читати';

  @override
  String get shopAny => 'Будь-яка назва читається як магазин';

  @override
  String get shopAnyText =>
      'Навіть написана малими літерами. Відмову, якої Vektor не знає, можна сприйняти як покупку.';

  @override
  String get shopAnyUndo => 'Читати лише явні назви';

  @override
  String get templateApp => 'Застосунок';

  @override
  String get templateAppHint =>
      'Ім’я пакета застосунку, наприклад com.example.bank. На телефоні з Android його можна вибрати зі списку.';

  @override
  String get templateAppMissing =>
      'Вкажіть, який застосунок надсилає сповіщення.';

  @override
  String get templateBefore => 'Прямо перед сумою';

  @override
  String get templateAfter => 'Відразу після суми';

  @override
  String get templatePlaceHint =>
      'Наприклад, знак валюти: у «Покупка 5,00 EUR» це «EUR» після суми. Якщо його немає, залиште порожнім. Для залишку те саме.';

  @override
  String get templateWhichBalance => 'Який залишок';

  @override
  String get templateHoldIf => 'Сума лише заблокована, якщо в тексті є';

  @override
  String get templateSkipIf => 'Пропускати, якщо в тексті є';

  @override
  String get templateWordsHint => 'Кілька слів через кому.';

  @override
  String get templateByHand => 'Написано вручну. Змінюйте у вкладці «Текст».';

  @override
  String get templateJson => 'Текст шаблону';

  @override
  String get templateJsonHint =>
      'Для тих, хто знає регулярні вирази. Форма показує той самий шаблон.';

  @override
  String get templateJsonWrong =>
      'Це не шаблон: перевірте дужки, лапки й коми.';

  @override
  String templateFieldsWrong(String fields) {
    return 'Виправте: $fields.';
  }

  @override
  String get templateSave => 'Зберегти шаблон';

  @override
  String get templateSaved => 'Шаблон збережено';

  @override
  String get templateLeave => 'Можливо, шаблон уже збережено';

  @override
  String get templateGone => 'Цей шаблон видалено на іншому пристрої';

  @override
  String get templateExport => 'Зберегти у файл';

  @override
  String get templateExportText =>
      'У файлі буде лише це. Ваших рахунків, сум, прикладів і ваших слів у ньому немає.';

  @override
  String get templateExportSave => 'Зберегти файл';

  @override
  String get templateExported => 'Файл збережено';

  @override
  String get templateNotExported => 'Файл не збережено';

  @override
  String get templateNotExportedText => 'Виберіть інше місце й повторіть.';

  @override
  String get templateImportTitle => 'Завантаження шаблону';

  @override
  String get templateImportText =>
      'Для сповіщень. У файлі немає рахунків, сум і текстів.';

  @override
  String get templateImportAccount => 'Для якого рахунку';

  @override
  String get templateImportAccountMissing => 'Виберіть рахунок.';

  @override
  String get templateImportNoAccounts => 'Спочатку додайте рахунок.';

  @override
  String get templateImportTry => 'Перевірте його на своєму сповіщенні';

  @override
  String get templateImportTryText =>
      'Його зробила інша людина. Після завантаження відкрийте його і вставте текст свого банку.';

  @override
  String get templateImportThere => 'Для цього застосунку вже є шаблон';

  @override
  String get templateImportThereText =>
      'На цьому пристрої замість нього працюватиме новий. Старий залишиться в списку.';

  @override
  String get templateImportAdd => 'Додати шаблон';

  @override
  String get templateImported => 'Шаблон додано';

  @override
  String get templateImportBad => 'Шаблон не прочитано';

  @override
  String get templateImportBadText =>
      'Файл пошкоджено або створено іншою версією. Нічого не змінилося.';

  @override
  String get templateImportAgain => 'Вибрати інший файл';

  @override
  String get templateDelete => 'Видалити шаблон';

  @override
  String get templateDeleteTitle => 'Видалити шаблон?';

  @override
  String get templateDeleteText =>
      'Записані операції залишаться. Нові сповіщення цього застосунку потраплять у розділ «Розбір» як нерозпізнані. Приклади на цьому пристрої теж видаляться.';

  @override
  String get templateDeleted => 'Шаблон видалено';

  @override
  String get wordName => 'Назва магазину або ім’я';

  @override
  String get nameTitle => 'Слово не зберігається';

  @override
  String get nameNotSaved =>
      'Імена й назви не потрапляють ні в шаблон, ні на сервер.';

  @override
  String get nameNotFound => 'Тут Vektor не може знайти магазин';

  @override
  String get nameNotFoundText =>
      'Банк ставить його між іншими словами, і незрозуміло, де закінчується назва. Такі операції ви введете вручну. Спробуйте інше сповіщення банку: порядок слів у ньому може бути іншим.';

  @override
  String get nameBack => 'Повернутися до шаблону';

  @override
  String unreadConflict(String expense, String income) {
    return '«$expense» — це витрата, а «$income» — надходження.';
  }

  @override
  String unreadConflictIncome(String expense, String income) {
    return '«$expense» — це витрата, а «$income» ви позначили як надходження. Якщо це помилка, приберіть слово нижче.';
  }

  @override
  String unreadConflictExpense(String expense, String income) {
    return '«$income» — це надходження, а «$expense» ви позначили як витрату. Якщо це помилка, приберіть слово нижче.';
  }

  @override
  String unreadConflictBoth(String expense, String income) {
    return 'Ви позначили «$expense» як витрату, а «$income» як надходження. Приберіть одне зі слів нижче.';
  }

  @override
  String templateUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count прикладу не розпізнаються',
      many: '$count прикладів не розпізнаються',
      few: '$count приклади не розпізнаються',
      one: '$count приклад не розпізнається',
    );
    return '$_temp0';
  }

  @override
  String get templateUnreadText =>
      'Операції з таких сповіщень доведеться вводити вручну.';

  @override
  String get templateCorrect => 'Виправити шаблон';

  @override
  String get templateSaveAnyway => 'Усе одно зберегти';

  @override
  String get templateNotSaved => 'Шаблон не збережено';

  @override
  String get templateNotSavedText => 'Те, що ви змінили, зникне.';

  @override
  String get templateTextFirst => 'Виправте текст, щоб повернутися до форми.';

  @override
  String get templateAppWrong =>
      'Ім’я має бути на зразок com.example.bank. Простіше зробити шаблон на телефоні з Android: там застосунок вибирають зі списку.';

  @override
  String get templateNotPortable => 'Шаблоном поки не можна поділитися';

  @override
  String templateNotPortableText(String word) {
    return 'Ваше слово «$word» є в правилі, написаному вручну. Приберіть його з правила у вкладці «Текст».';
  }

  @override
  String get templateSaveTitle => 'Зберегти шаблон?';

  @override
  String get assignTitle => 'Що це було?';

  @override
  String get assignPeople => 'Люди й непередбачене';

  @override
  String assignPeopleLeft(String amount) {
    return 'у цьому періоді залишилося $amount';
  }

  @override
  String get assignOwn => 'Між своїми рахунками';

  @override
  String get assignArchived =>
      'Рахунок в архіві: відповідь врахується, коли рахунок буде відновлено';

  @override
  String get assignPayout => 'Виплата';

  @override
  String get assignPayoutNote => 'Відкриється підтвердження';

  @override
  String get assignIncomeNote => 'Увійде в «можна витратити»';

  @override
  String get assignSavings => 'У скарбничку або подушку';

  @override
  String get assignElse => 'Щось інше';

  @override
  String get assignChange => 'Змінити, що це було';

  @override
  String get assignSay => 'Сказати, що це було';

  @override
  String get assignSaved => 'Збережено';

  @override
  String assignReserveBecomes(String amount) {
    return 'Резерв становитиме $amount.';
  }

  @override
  String get assignWhichEvent => 'Яка подія?';

  @override
  String get assignWhichPayment => 'Який платіж?';

  @override
  String assignEventEffect(String planned, String spent) {
    return 'Очікувалося $planned, витрачено $spent';
  }

  @override
  String get assignPaid => 'Платіж стане сплаченим';

  @override
  String get assignPaidText => 'Навіть якщо сума відрізняється від плану.';

  @override
  String get assignMissing => 'Виберіть, що це було.';

  @override
  String get assignOneSide => 'Видно лише одну сторону';

  @override
  String get assignCameTo => 'Надійшли на рахунок';

  @override
  String get assignLeft => 'Пішли з рахунку';

  @override
  String get assignOtherLater =>
      'Якщо друга сторона з’явиться пізніше, вийде один переказ.';

  @override
  String get assignRefused => 'Не вдалося зберегти';

  @override
  String get assignRefusedText =>
      'План або операція відтоді змінилися. Поверніться і виберіть знову.';

  @override
  String get assignClosed => 'Нею сплачено платіж закритого періоду';

  @override
  String get assignClosedText =>
      'Те, що пораховано в закритому періоді, залишається.';

  @override
  String get transactionPeople => 'для людей і на непередбачене';

  @override
  String get transactionPayout => 'виплата';

  @override
  String reviewDoneAs(String amount, String what) {
    return '$amount: $what';
  }

  @override
  String assignFromLine(String amount) {
    return '$amount із суми на період';
  }

  @override
  String assignFromReserve(String amount) {
    return '$amount з резерву';
  }

  @override
  String assignUncovered(String amount) {
    return 'не покрито $amount';
  }

  @override
  String wordIsName(String word) {
    return '«$word» — це назва: такі операції вводьте вручну або вставте інший приклад.';
  }

  @override
  String get assignPaymentsHidden => 'Немає в списку';

  @override
  String get assignPaymentsMarked => 'Усі платежі вже позначено';

  @override
  String assignPaymentHidden(String name, String state) {
    return '$name: $state.';
  }

  @override
  String get assignPaidElse => 'Сплачено іншою операцією';

  @override
  String get assignPaymentsHiddenText =>
      'Щоб вибрати такий платіж, спочатку позначте його несплаченим у розділі «План».';

  @override
  String get assignNothingToChoose => 'Вибирати немає з чого.';

  @override
  String get sampleChoose => 'Виберіть сповіщення';

  @override
  String get samplePaste => 'Або вставте текст';

  @override
  String get savedTitle => 'Збережені на цьому пристрої';

  @override
  String get savedDays => 'За останні 90 днів.';

  @override
  String get savedMore => 'Показати ще';

  @override
  String get templateRerun => 'Зберегти й повторити на збережених сповіщеннях';

  @override
  String get rerunTitle => 'Повторне читання';

  @override
  String get rerunRunning => 'Читаємо збережені сповіщення';

  @override
  String rerunNew(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нової операції',
      many: '$count нових операцій',
      few: '$count нові операції',
      one: '$count нова операція',
      zero: 'Нових операцій немає',
    );
    return '$_temp0';
  }

  @override
  String get rerunText =>
      'Зі сповіщень, збережених на цьому пристрої за останні 90 днів.';

  @override
  String get rerunWaiting => 'Надішлються, коли з’явиться з’єднання';

  @override
  String get rerunLeft => 'Більше не в розборі';

  @override
  String get rerunKnown => 'Записані раніше, не змінені';

  @override
  String get rerunDismissed => 'Відхилені раніше, не змінені';

  @override
  String get rerunUnread => 'Досі не розпізнані';

  @override
  String get rerunReview => 'Перейти в «Розбір»';

  @override
  String get rerunDone => 'Готово';

  @override
  String get rerunBack => 'Повернутися до шаблону';

  @override
  String get rerunNone => 'На цьому пристрої немає збережених сповіщень';

  @override
  String get rerunNoneText => 'Повторіть на телефоні, який їх отримав.';

  @override
  String get rerunNotChosen => 'Цей пристрій більше не читає цей застосунок';

  @override
  String get rerunNotChosenText =>
      'Шаблон збережено. Зі збережених сповіщень нічого не запишеться, поки застосунок знову не читатиметься.';

  @override
  String get rerunNoAccount => 'У цього застосунку немає рахунку';

  @override
  String get rerunNoAccountText =>
      'Шаблон збережено. Виберіть рахунок, і збережені сповіщення прочитаються.';

  @override
  String get rerunFailed => 'Прочитано не все';

  @override
  String get rerunFailedText =>
      'Що вже записано, залишиться, і двічі нічого не запишеться.';

  @override
  String get unrecognizedTitle => 'Нерозпізнане сповіщення';

  @override
  String get unrecognizedUnbound => 'Не прив’язано до рахунку';

  @override
  String get unrecognizedHere => 'Текст є лише на цьому пристрої.';

  @override
  String get unrecognizedGone => 'Тексту вже немає на цьому пристрої.';

  @override
  String unrecognizedElsewhere(String name) {
    return 'Текст на пристрої $name';
  }

  @override
  String get unrecognizedCreate => 'Створити шаблон із цього тексту';

  @override
  String get unrecognizedCorrect => 'Виправити шаблон';

  @override
  String get unrecognizedDismiss => 'Відхилити';

  @override
  String get unrecognizedEnter => 'Ввести вручну';

  @override
  String get unrecognizedDismissed => 'Відхилено, нічого не записано';

  @override
  String get unrecognizedEntered => 'Введено вручну';

  @override
  String get unrecognizedRun => 'Зберегти й повторити';

  @override
  String get unrecognizedDismissTitle => 'Відхилити сповіщення?';

  @override
  String get unrecognizedDismissExpense =>
      'Витрату не буде записано, скасувати це не можна.';

  @override
  String get unrecognizedDismissText =>
      'Нічого не буде записано, скасувати це не можна.';

  @override
  String get sources => 'Сповіщення банків';

  @override
  String get sourcesNoneShort => 'Не підключено';

  @override
  String sourcesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Читаються $count застосунку',
      many: 'Читаються $count застосунків',
      few: 'Читаються $count застосунки',
      one: 'Читається $count застосунок',
    );
    return '$_temp0';
  }

  @override
  String get sourcesAndroidShort => 'Лише на Android';

  @override
  String get sourcesThisPhone => 'Цей телефон';

  @override
  String get sourcesNone => 'Банківські застосунки не підключено';

  @override
  String get sourcesNoneText =>
      'Залишки й покупки можуть надходити зі сповіщень вашого банку.';

  @override
  String get sourcesConnect => 'Підключити';

  @override
  String get sourcesConnectAnother => 'Підключити ще застосунок';

  @override
  String get sourcesOff => 'Сповіщення банків не читаються';

  @override
  String get sourcesOffText =>
      'На цьому телефоні Vektor не має доступу до сповіщень.';

  @override
  String get sourcesRestore => 'Відновити';

  @override
  String get sourcesEachPhone => 'У кожного телефона свій список застосунків.';

  @override
  String get sourcesAndroid =>
      'Автоматичне введення зі сповіщень доступне лише на Android';

  @override
  String get sourcesAndroidText =>
      'На цьому пристрої можна імпортувати виписку або ввести операції вручну. Те, що Vektor прочитає на телефоні з Android, з’явиться і тут.';

  @override
  String get sourceRead => 'читається';

  @override
  String get sourceNotRead => 'не читається';

  @override
  String get sourceLast => 'Останнє сповіщення';

  @override
  String get sourceNever => 'ще не було';

  @override
  String silenceTitle(String app, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count днів',
      few: '$count дні',
      one: '$count день',
    );
    return 'Від «$app» немає сповіщень $_temp0';
  }

  @override
  String get silenceText => 'Перевірте доступ або введіть залишок.';

  @override
  String get silenceCheck => 'Перевірити доступ';

  @override
  String get silenceHide => 'Сховати до наступного сповіщення';

  @override
  String get silenceHidden =>
      'Попередження про мовчання сховано до наступного сповіщення.';

  @override
  String sourceSilent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count днів',
      few: '$count дні',
      one: '$count день',
    );
    return 'мовчить $_temp0';
  }

  @override
  String get sourceSilenceDays => 'Попередити, якщо мовчить';

  @override
  String sourceDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count днів',
      few: '$count дні',
      one: '$count день',
    );
    return '$_temp0';
  }

  @override
  String crowdedTitle(String app) {
    return 'Приберіть сповіщення «$app»';
  }

  @override
  String crowdedText(int count) {
    return 'На телефоні їх уже $count. Змахніть їх зі шторки сповіщень. Android зберігає не більше ніж 50 від одного застосунку, покупки понад цю кількість втрачаються.';
  }

  @override
  String get sourceNoAccount => 'Не прив’язано до рахунку';

  @override
  String get sourceNoAccountText =>
      'Його сповіщення чекають у розборі, поки ви не виберете рахунок.';

  @override
  String get sourceNoTemplate => 'шаблону поки немає';

  @override
  String get sourceGone => 'Цього застосунку більше немає на телефоні.';

  @override
  String get sourceDroppedText =>
      'Вони схожі на повідомлення з одноразовим кодом, або в них є слова, які пропускає шаблон. Їхні тексти не збережено. Якщо якоїсь покупки бракує, введіть її вручну.';

  @override
  String get sourceTitle => 'Джерело сповіщень';

  @override
  String get sourceAccount => 'Рахунок';

  @override
  String get sourceTemplate => 'Шаблон';

  @override
  String get sourceTemplateNone => 'Без шаблону';

  @override
  String get sourceTemplateNoneText =>
      'Сповіщення потраплять у розбір. Зробіть шаблон із першого, і наступні прочитаються самі.';

  @override
  String get sourceTemplateSame => 'Шаблон цього застосунку';

  @override
  String sourceTemplateNumber(int number) {
    return 'Шаблон $number';
  }

  @override
  String get sourceConnected => 'Підключено';

  @override
  String get sourceAccountMissing => 'Виберіть рахунок.';

  @override
  String get sourceChooseAccount => 'Вибрати рахунок';

  @override
  String get sourceSaved => 'Збережено';

  @override
  String get sourceStop => 'Не читати цей застосунок';

  @override
  String get sourceStopTitle => 'Більше не читати цей застосунок?';

  @override
  String get sourceStopText =>
      'Нові сповіщення не читатимуться. Записані операції залишаться. Збережені тексти залишаться на цьому телефоні, поки їм не виповниться 90 днів.';

  @override
  String get sourceStopAction => 'Не читати';

  @override
  String get sourceStopped => 'Застосунок більше не читається';

  @override
  String get connectRead => 'Що прочитає застосунок';

  @override
  String get connectReadChosen => 'Лише сповіщення банків, які ви виберете.';

  @override
  String get connectReadHere => 'Розбираються вони на цьому телефоні.';

  @override
  String get connectReadKept =>
      'Початковий текст зберігається лише на цьому телефоні, 90 днів.';

  @override
  String get connectReadServer =>
      'Сервер отримує готові операції і список застосунків, які читаються: назву й пакет. Про нерозпізнане сповіщення він отримує лише позначку, без тексту.';

  @override
  String get connectNotNow => 'Не зараз';

  @override
  String get connectOpenSettings => 'До налаштувань';

  @override
  String get connectDone => 'Готово, далі';

  @override
  String get connectRestricted => 'Дозвольте обмежені налаштування';

  @override
  String get connectRestricted1 =>
      'Відкрийте сторінку цього застосунку в налаштуваннях телефона.';

  @override
  String get connectRestricted2 => 'Натисніть на три крапки вгорі.';

  @override
  String get connectRestricted3 =>
      'Виберіть «Дозволити обмежені налаштування».';

  @override
  String get connectRestrictedWhy => 'Навіщо це потрібно';

  @override
  String get connectRestrictedWhyText =>
      'Застосунок установлено з файлу, а не з магазину.';

  @override
  String get connectRestrictedNone => 'Такого пункту немає?';

  @override
  String get connectRestrictedNoneText =>
      'Переходьте до наступного кроку. Якщо телефон не дасть увімкнути там Vektor, поверніться сюди: після цього пункт з’явиться.';

  @override
  String get connectAccess => 'Надайте доступ до сповіщень';

  @override
  String get connectAccess1 =>
      'Відкрийте список застосунків із доступом до сповіщень.';

  @override
  String get connectAccess2 => 'Увімкніть Vektor.';

  @override
  String get connectAccess3 => 'Поверніться сюди.';

  @override
  String get connectAccessWarning => 'Телефон попередить вас';

  @override
  String get connectAccessWarningText =>
      'Він скаже, що Vektor зможе читати всі сповіщення. Vektor читає й зберігає лише сповіщення вибраних застосунків. Забрати доступ можна в тому самому списку будь-коли.';

  @override
  String get connectNotGranted => 'Доступ не надано';

  @override
  String get connectNotGrantedText =>
      'Підключення зупинилося на цьому кроці. Увімкніть Vektor у списку. Якщо телефон не дозволяє, спочатку дозвольте обмежені налаштування.';

  @override
  String get connectGranted => 'Доступ надано';

  @override
  String get connectGrantedText =>
      'Тепер телефон не повинен присипляти застосунок.';

  @override
  String get connectCheckText =>
      'Vektor може читати сповіщення. Перевірте й решту.';

  @override
  String get connectCheck1 =>
      'Сповіщення ввімкнено в застосунку банку й дозволено для нього в налаштуваннях телефона.';

  @override
  String get connectCheck2 =>
      'Телефон не присипляє Vektor: заощадження заряду для нього вимкнено, автозапуск дозволено.';

  @override
  String get connectCheck3 =>
      'Якщо ви не користуєтеся цією карткою, сховайте попередження до наступного сповіщення.';

  @override
  String get connectOpenVektor => 'До налаштувань Vektor';

  @override
  String get connectAwake => 'Не давайте застосунку заснути';

  @override
  String get connectAwake1 => 'Вимкніть для Vektor заощадження заряду.';

  @override
  String get connectAwake2 =>
      'Дозвольте автозапуск, якщо на телефоні є таке налаштування.';

  @override
  String get connectAwakeHint => 'Де це знайти';

  @override
  String get connectAwakeHintText =>
      'Зазвичай: Акумулятор, «Без обмежень».\nXiaomi, Redmi, POCO: «Автозапуск», і Контроль активності, «Немає обмежень».\nHuawei, Honor: Акумулятор, Запуск програм, керування вручну.';

  @override
  String get connectChoose => 'Виберіть застосунки банків';

  @override
  String get connectChooseNone => 'Виберіть хоча б один застосунок.';

  @override
  String get connectAppMissing =>
      'Банку немає в списку? Спочатку встановіть його застосунок на цей телефон і ввійдіть у нього.';

  @override
  String get connectAppsFailed => 'Не вдалося отримати список застосунків';

  @override
  String connectAccountOf(String app) {
    return 'Виберіть рахунок для «$app».';
  }

  @override
  String get connectAsks =>
      'Потім телефон може запитати, чи можна Vektor показувати сповіщення. Це потрібно, лише щоб попередити, якщо банк замовкне. Усе інше працює і без цього.';

  @override
  String connectReadApps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Читати $count застосунку',
      many: 'Читати $count застосунків',
      few: 'Читати $count застосунки',
      one: 'Читати $count застосунок',
    );
    return '$_temp0';
  }

  @override
  String get setupNotifications => 'Нехай залишок оновлюється сам';

  @override
  String get setupNotificationsText =>
      'Застосунок може читати сповіщення вашого банку. Тоді повсякденні покупки взагалі не доведеться вводити.';

  @override
  String get setupNotificationsNote =>
      'Лише застосунки, які ви виберете, а тексти залишаються на цьому телефоні. Можна пізніше: «Ще», «Сповіщення банків».';

  @override
  String get setupNotificationsConnect => 'Підключити сповіщення';

  @override
  String get setupNotificationsSkip => 'Пропустити';

  @override
  String sourceDropped(int count) {
    return 'Пропущено сповіщень за 90 днів: $count';
  }

  @override
  String get sourceDroppedShort => 'коди й слова, які пропускаються';

  @override
  String get sourceGoneText =>
      'Якщо він не потрібен, виберіть «Не читати цей застосунок».';

  @override
  String get sourcesNoAccess => 'Немає доступу';

  @override
  String get sourcesSavedNoAccess =>
      'Збережено. Vektor не має доступу до сповіщень';

  @override
  String get sourcesAccessLeft => 'Vektor досі має доступ до сповіщень';

  @override
  String get sourcesAccessLeftText =>
      'Без вибраних застосунків нічого не читається. Щоб забрати доступ, вимкніть Vektor у списку на телефоні.';

  @override
  String get statementTitle => 'Імпорт виписки';

  @override
  String get statementEntryText => 'Операції з файлу вашого банку';

  @override
  String get statementChoose => 'Виберіть файл із банку';

  @override
  String get statementFormats =>
      'CSV, PDF, PDF із вкладеннями або підписаний файл .p7s. Не більше ніж 20 МБ і 10 000 рядків.';

  @override
  String get statementAccount => 'Операції потраплять на рахунок';

  @override
  String get statementChooseFile => 'Вибрати файл';

  @override
  String get statementPrivacy => 'Файл залишається на цьому пристрої';

  @override
  String get statementPrivacyText =>
      'На сервер надсилаються лише операції з їхніми повними текстами, залишок та ім’я файлу. У них бувають імена й номери рахунків.';

  @override
  String get statementBefore => 'Імпортовано раніше';

  @override
  String statementLines(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count рядка',
      many: '$count рядків',
      few: '$count рядки',
      one: '$count рядок',
    );
    return '$date, $_temp0';
  }

  @override
  String get statementOffline => 'Імпорт запрацює, коли з’явиться з’єднання.';

  @override
  String get statementChange => 'Змінити';

  @override
  String get statementChangeSpoken => 'Вибрати інший файл';

  @override
  String get statementReading => 'Читаємо файл';

  @override
  String get statementReadingText => 'Великий файл може читатися до хвилини.';

  @override
  String get statementCancel => 'Скасувати';

  @override
  String get statementPassword => 'Пароль файлу';

  @override
  String get statementPasswordHint =>
      'Він не зберігається: його вводять під час кожного імпорту.';

  @override
  String get statementPasswordWrong =>
      'Неправильний пароль. Нічого не записано.';

  @override
  String get statementPasswordMissing => 'Введіть пароль.';

  @override
  String get statementPasswordOpen => 'Відкрити файл';

  @override
  String get statementNoTemplate => 'Жоден шаблон не підійшов до файлу';

  @override
  String get statementNoTemplateText => 'Виберіть, за яким його прочитати.';

  @override
  String get statementNoTemplates =>
      'Шаблон вказує, у якому стовпці дата, сума й назва. Для виписок у вас поки немає жодного.';

  @override
  String get statementTooLarge =>
      'Файл завеликий: не більше ніж 20 МБ і 10 000 рядків, вивантажте коротший період';

  @override
  String get statementNothing => 'Нічого не записано.';

  @override
  String statementUnreadable(String reason) {
    return 'Не вдалося прочитати файл: $reason';
  }

  @override
  String get statementReasonTooLarge => 'усередині забагато даних';

  @override
  String get statementReasonTimeout => 'читання триває надто довго';

  @override
  String get statementReasonDamaged => 'він пошкоджений';

  @override
  String get statementReasonFailed => 'застосунок не зміг його відкрити';

  @override
  String get statementReasonProtection => 'застосунок не знає такого захисту';

  @override
  String get statementReasonNoContent => 'у ньому є підпис, але немає виписки';

  @override
  String get statementReasonTemplate => 'шаблон для іншого файлу';

  @override
  String statementAlready(String date) {
    return 'Цей файл уже імпортовано: $date';
  }

  @override
  String get statementAlreadyText => 'Нових операцій не з’явиться.';

  @override
  String get statementSignature => 'Підпис недійсний';

  @override
  String get statementSignatureText =>
      'Файл могли змінити після того, як банк його підписав.';

  @override
  String get statementUnverified => 'Підпис не можна перевірити';

  @override
  String get statementSignatureUnknown => 'Застосунок не знає такого підпису.';

  @override
  String get statementSignatureWeak =>
      'Він старого зразка, його можна підробити.';

  @override
  String get statementSignatureNobody => 'У файлі не сказано, чий це підпис.';

  @override
  String get statementSignatureNone =>
      'Файл виглядає як підписаний, але підпису в ньому немає.';

  @override
  String get statementAnyway => 'Усе одно прочитати';

  @override
  String get statementCheck => 'Перевірте виписку';

  @override
  String get statementChecking => 'Перевіряємо';

  @override
  String statementRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'рядка прочитано',
      many: 'рядків прочитано',
      few: 'рядки прочитано',
      one: 'рядок прочитано',
    );
    return '$_temp0';
  }

  @override
  String get statementUnread => 'не прочитано';

  @override
  String statementPeriod(String account, String from, String to) {
    return '$account, $from – $to';
  }

  @override
  String statementTotal(String amount) {
    return 'Нових на $amount';
  }

  @override
  String statementNew(int count) {
    return 'Нові $count';
  }

  @override
  String statementNewNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Їх буде записано. $count з них чекатимуть у розділі «Розбір».',
      many: 'Їх буде записано. $count з них чекатимуть у розділі «Розбір».',
      few: 'Їх буде записано. $count з них чекатимуть у розділі «Розбір».',
      one: 'Їх буде записано. $count з них чекатиме в розділі «Розбір».',
      zero: 'Їх буде записано.',
    );
    return '$_temp0';
  }

  @override
  String get statementNoNew => 'Нового у файлі немає.';

  @override
  String statementKnown(int count) {
    return 'Відомі $count';
  }

  @override
  String get statementKnownNote =>
      'Їх уже записано, вдруге вони не додадуться.';

  @override
  String statementSame(int count) {
    return 'Повтор? $count';
  }

  @override
  String get statementSameNote =>
      'Вони схожі на операції, які вже є. Після імпорту скажіть у розділі «Розбір», чи це те саме.';

  @override
  String statementHold(int count) {
    return 'Було блокування $count';
  }

  @override
  String get statementHoldNote =>
      'Банк раніше блокував ці гроші, а тепер списав. Після імпорту скажіть у розділі «Розбір», чи це те саме.';

  @override
  String statementMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Показати ще $count',
      many: 'Показати ще $count',
      few: 'Показати ще $count',
      one: 'Показати ще $count',
    );
    return '$_temp0';
  }

  @override
  String get statementLeftOut => 'Не прочитано, імпортовано не буде';

  @override
  String statementLine(int number, String reason) {
    return 'рядок $number: $reason';
  }

  @override
  String get statementLineNoAmount => 'немає суми';

  @override
  String get statementLineZero => 'сума 0';

  @override
  String get statementLineCurrency => 'інша валюта';

  @override
  String get statementLineNoDate => 'дату не розпізнано';

  @override
  String get statementLineCells => 'стовпці в рядку збилися, сума незрозуміла';

  @override
  String get statementLineBalance =>
      'залишок після нього не сходиться, сума може бути неправильною';

  @override
  String get statementLineFuture => 'дата в майбутньому';

  @override
  String statementBalance(String date, String amount) {
    return 'Залишок на кінець $date: $amount';
  }

  @override
  String get statementBalanceNote =>
      'Якщо це найновіший залишок рахунку, застосунок рахує від нього. Різниця, яку він не може пояснити, піде в повсякденні витрати, а велика — у розділ «Розбір».';

  @override
  String get statementNoBalance => 'Залишку у файлі немає';

  @override
  String get statementNoBalanceNote =>
      'Суму на рахунку змінять лише нові операції, пізніші за його останній залишок.';

  @override
  String get statementImport => 'Імпортувати';

  @override
  String get statementImportRest => 'Імпортувати решту';

  @override
  String get statementImporting => 'Імпортуємо';

  @override
  String get statementMaybe =>
      'Виписку, можливо, вже імпортовано. Повторіть: двічі нічого не запишеться.';

  @override
  String get statementLeave => 'Виписку, можливо, вже імпортовано';

  @override
  String get statementLeaveText =>
      'Коли з’явиться з’єднання, пошукайте файл у списку «Імпортовано раніше».';

  @override
  String get statementEmpty => 'Імпортувати нічого';

  @override
  String get statementEmptyText => 'Шаблон не знайшов у цьому файлі операцій.';

  @override
  String get statementAllIncome => 'Усі суми — доходи';

  @override
  String get statementAllIncomeText =>
      'Якщо тут були витрати, шаблон читає файл неправильно: не імпортуйте його.';

  @override
  String statementStatus(String name) {
    return 'У файлі є стовпець «$name»';
  }

  @override
  String get statementStatusText =>
      'Застосунок його не враховує: кожен рядок імпортується як завершена операція. Перевірте, чи немає серед них відхилених і незавершених.';

  @override
  String get statementOthers => 'У файлі кілька виписок';

  @override
  String get statementOthersText => 'Прочитано лише першу.';

  @override
  String get statementNoYear => 'У датах файлу немає року';

  @override
  String get statementNoYearText =>
      'Застосунок бере останній рік, що підходить. Якщо виписка давніша, не імпортуйте її.';

  @override
  String get statementDone => 'Імпорт завершено';

  @override
  String statementRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Записано $count операції',
      many: 'Записано $count операцій',
      few: 'Записано $count операції',
      one: 'Записано $count операцію',
      zero: 'Нових операцій немає',
    );
    return '$_temp0';
  }

  @override
  String statementKnownDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count вже було записано.',
      many: '$count вже було записано.',
      few: '$count вже було записано.',
      one: '$count вже було записано.',
    );
    return '$_temp0';
  }

  @override
  String get statementDoneText => 'Їх видно в історії рахунку.';

  @override
  String statementReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count операції чекають на розбір',
      many: '$count операцій чекають на розбір',
      few: '$count операції чекають на розбір',
      one: '$count операція чекає на розбір',
    );
    return '$_temp0';
  }

  @override
  String statementReviewSame(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count можливого повтору чекають на розбір',
      many: '$count можливих повторів чекають на розбір',
      few: '$count можливі повтори чекають на розбір',
      one: '$count можливий повтор чекає на розбір',
    );
    return '$_temp0';
  }

  @override
  String statementReviewHold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count блокування та їхні списання чекають на розбір',
      many: '$count блокувань та їхні списання чекають на розбір',
      few: '$count блокування та їхні списання чекають на розбір',
      one: '$count блокування і його списання чекають на розбір',
    );
    return '$_temp0';
  }

  @override
  String statementBalanceOn(String date) {
    return 'Залишок на $date';
  }

  @override
  String get statementUnreadLines => 'Рядків не прочитано';

  @override
  String get statementToFeed => 'До стрічки';

  @override
  String get statementAgain => 'Імпортувати інший файл';

  @override
  String statementSizeKb(int size) {
    return '$size КБ';
  }

  @override
  String statementSizeMb(int size) {
    return '$size МБ';
  }

  @override
  String get statementSaved => 'Що сервер збереже під час імпорту';

  @override
  String statementSavedText(String name) {
    return 'Тексти прочитаних рядків, зокрема з іменами й номерами рахунків, номери, які дає їм банк, залишок, ім’я файлу «$name», перший і останній день, кількість рядків і відбиток файлу, за яким той самий файл упізнається знову. Сам файл не надсилається.';
  }

  @override
  String get statementLeaveTitle => 'Закрити імпорт?';

  @override
  String get statementLeftOutText => 'Якщо це операції, введіть їх вручну.';

  @override
  String statementBalanceNew(String now, String amount, String date) {
    return 'Зараз на рахунку $now. Після імпорту застосунок вважатиме, що на кінець $date на ньому $amount. Різницю, яку він не може пояснити, він віднесе до повсякденних витрат, велику надішле в розділ «Розбір».';
  }

  @override
  String statementBalanceOld(String now) {
    return 'У рахунку є новіший залишок, імпорт його не змінить: $now.';
  }

  @override
  String statementBalanceKept(String now) {
    return 'Імпорт не змінить залишку на рахунку: $now.';
  }

  @override
  String statementBalanceLater(String now, String date) {
    return 'Зараз на рахунку $now. Лише нові операції після $date його змінять.';
  }

  @override
  String get statementWasLeftOut => 'Не прочитано й не імпортовано';

  @override
  String get statementUnchecked => 'Виписку ще не перевірено';

  @override
  String get statementUncheckedText =>
      'Натисніть «Повторити», щоб побачити, що в ній нового.';

  @override
  String get templateForNotifications => 'Для сповіщень';

  @override
  String get templateForNotificationsText =>
      'Застосунок читає їх на цьому телефоні';

  @override
  String get templateForStatements => 'Для виписок';

  @override
  String get templateForStatementsText => 'Файли CSV або PDF з банку';

  @override
  String get templateOfStatements => 'Шаблон для виписок';

  @override
  String templateStatementRow(String type) {
    return 'Виписки, $type';
  }

  @override
  String get statementCreateTemplate => 'Створити шаблон';

  @override
  String get statementFixTemplate => 'Виправити шаблон';

  @override
  String get statementSampleTitle => 'Виберіть виписку';

  @override
  String get statementSampleText =>
      'Візьміть будь-яку виписку цього банку: за нею складається шаблон, і відразу видно, що з неї прочитано.';

  @override
  String get statementSamplePrivate =>
      'Зберігається лише шаблон: де у файлі дата, сума й назва і за чим файл упізнається.';

  @override
  String get statementSampleNoText => 'У цьому файлі немає тексту';

  @override
  String get statementSampleNoTextHint =>
      'Можливо, це скан. Завантажте виписку з банку в CSV або PDF.';

  @override
  String get statementSampleNone =>
      'Виберіть виписку, щоб побачити, що з неї прочитано.';

  @override
  String get statementSampleChoose => 'Вибрати файл для прикладу';

  @override
  String get statementSampleAnother => 'Інший файл для прикладу';

  @override
  String get statementTrialMissing =>
      'Заповніть позначені поля, і стане видно, що прочитано.';

  @override
  String get statementTrialLines => 'Рядки';

  @override
  String statementTrialCount(int read, int unread) {
    return 'прочитано $read, не прочитано $unread';
  }

  @override
  String statementTrialReason(int count, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count рядка',
      many: '$count рядків',
      few: '$count рядки',
      one: '$count рядок',
    );
    return '$_temp0: $reason';
  }

  @override
  String statementTrialBalanceOn(String date) {
    return 'Залишок на $date';
  }

  @override
  String get statementTrialNoBalance => 'не прочитано';

  @override
  String get statementTrialOther => 'Шаблон не впізнає цей файл';

  @override
  String get statementTrialOtherText => 'Перевірте, за чим він упізнає файл.';

  @override
  String get statementTrialBalance => 'Стовпець залишку, можливо, не підходить';

  @override
  String statementTrialBalanceText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Без нього читаються $count рядка.',
      many: 'Без нього читаються $count рядків.',
      few: 'Без нього читаються $count рядки.',
      one: 'Без нього читається $count рядок.',
    );
    return '$_temp0 Але тоді залишок на рахунку не буде взято з файлу.';
  }

  @override
  String get statementTrialBalanceOff => 'Не читати залишок';

  @override
  String get statementTrialAllIncomeText =>
      'Якщо тут були витрати, змініть, що означає мінус, або виберіть інший стовпець.';

  @override
  String get statementFormNothing => 'Із цього файлу поки нічого не прочитано.';

  @override
  String get statementFieldName => 'Назва в списку';

  @override
  String get statementFieldNameHint =>
      'Наприклад, назва банку. У файл під час вивантаження вона не потрапляє.';

  @override
  String get statementFieldNameWrong => 'Назва задовга.';

  @override
  String get statementFieldType => 'Тип файлу';

  @override
  String get statementFieldHeader => 'Упізнавати за рядком із назвами стовпців';

  @override
  String get statementFieldNoHeader => 'Такого рядка у файлі немає';

  @override
  String get statementFieldPage => 'Упізнавати за текстом на сторінці 1';

  @override
  String get statementFieldPageHint =>
      'Текст, однаковий у всіх виписках цього банку, наприклад заголовок. Не ваше ім’я і не номер: він збережеться на сервері й потрапить у вивантажений файл.';

  @override
  String get statementFieldFileName => 'І за частиною імені файлу';

  @override
  String get statementFieldFileNameHint =>
      'Та частина, що однакова щомісяця. Можна залишити порожнім, якщо файл упізнається за текстом усередині.';

  @override
  String statementFieldFileNameOf(String name) {
    return 'Цей файл називається «$name». Введіть частину, яка однакова щомісяця. Можна залишити порожнім, якщо файл упізнається за текстом усередині.';
  }

  @override
  String get statementFieldMark =>
      'Задовгий текст або в ньому довгий номер, наприклад картки. Візьміть частину без нього.';

  @override
  String get statementFieldEncoding => 'Кодування';

  @override
  String get statementFieldSeparator => 'Роздільник';

  @override
  String get statementSemicolon => '; крапка з комою';

  @override
  String get statementComma => ', кома';

  @override
  String get statementTab => 'табуляція';

  @override
  String get statementPoint => '. крапка';

  @override
  String get statementFieldDecimal => 'Десятковий роздільник';

  @override
  String get statementFieldDates => 'Формат дати';

  @override
  String get statementDateLetters => 'ДМР';

  @override
  String get statementFieldDate => 'Дата';

  @override
  String get statementFieldDescription => 'Опис';

  @override
  String get statementFieldDescriptionText =>
      'Тексти цих стовпців з’єднуються в тому порядку, у якому ви їх вибираєте.';

  @override
  String get statementFieldAmounts => 'Суми записано';

  @override
  String get statementAmountsOne => 'в одному стовпці';

  @override
  String get statementAmountsTwo => 'витрати й доходи окремо';

  @override
  String get statementFieldAmount => 'Сума';

  @override
  String get statementFieldSign => 'Витрату записано';

  @override
  String get statementSignMinus => 'з мінусом';

  @override
  String get statementSignPlus => 'без мінуса';

  @override
  String get statementFieldExpense => 'Витрати';

  @override
  String get statementFieldIncome => 'Доходи';

  @override
  String get statementFieldCurrency => 'Валюта';

  @override
  String get statementFieldCurrencyHint =>
      'З нею читаються лише рядки у валюті рахунку.';

  @override
  String get statementFieldBankId => 'Номер операції в банку';

  @override
  String get statementFieldBankIdHint =>
      'Допомагає не записати операцію двічі.';

  @override
  String get statementFieldNone => 'немає такого стовпця';

  @override
  String get statementFieldBalance => 'Залишок';

  @override
  String get statementBalanceNone => 'не читати';

  @override
  String get statementBalanceColumn => 'у стовпці';

  @override
  String get statementBalanceText => 'після тексту';

  @override
  String get statementFieldBalanceColumn => 'Стовпець залишку';

  @override
  String get statementFieldBalanceLine => 'Найновіший рядок';

  @override
  String get statementBalanceFirst => 'вгорі';

  @override
  String get statementBalanceLast => 'внизу';

  @override
  String get statementFieldBalanceAfter => 'Текст перед залишком';

  @override
  String get statementFieldBalanceAfterHint => 'Наприклад, «Вихідний залишок».';

  @override
  String get statementFieldMissing => 'Заповніть це поле.';

  @override
  String statementColumn(int number) {
    return 'стовпець $number';
  }

  @override
  String statementColumnNamed(int number, String name) {
    return 'стовпець $number, $name';
  }

  @override
  String get statementColumnEmpty => 'порожньо';

  @override
  String statementColumnHas(String samples) {
    return 'У ньому: $samples';
  }

  @override
  String get statementColumnsDone => 'Готово';

  @override
  String get statementPageTitle => 'Позначте стовпці';

  @override
  String get statementPageText =>
      'Пересуньте лінії між стовпцями, потім скажіть, що в кожному.';

  @override
  String get statementPageLeft => 'Лінію лівіше';

  @override
  String get statementPageRight => 'Лінію правіше';

  @override
  String get statementPageAdd => 'Розділити стовпець';

  @override
  String get statementPageRemove => 'З’єднати з попереднім';

  @override
  String get statementExportText =>
      'У файлі лише це. Перевірте, що в ньому немає вашого імені й номерів.';

  @override
  String get statementTemplateDelete =>
      'Записані операції залишаться. Для наступної виписки цього банку знадобиться інший шаблон.';

  @override
  String get statementJsonHint =>
      'Форма показує той самий шаблон. Кількість стовпців завжди береться з файлу.';

  @override
  String get statementFormSample =>
      'Виберіть файл для прикладу: з нього береться кількість стовпців.';

  @override
  String statementTrialColumns(int now, int was) {
    String _temp0 = intl.Intl.pluralLogic(
      now,
      locale: localeName,
      other: 'У файлі $now стовпця',
      many: 'У файлі $now стовпців',
      few: 'У файлі $now стовпці',
      one: 'У файлі $now стовпець',
    );
    return '$_temp0, а шаблон зроблено для $was';
  }

  @override
  String get statementTrialColumnsText =>
      'Якщо зберегти, шаблон читатиме такі файли, як цей, а попередні може не прочитати.';

  @override
  String statementFormFields(String fields) {
    return 'Заповніть: $fields.';
  }

  @override
  String statementFormFieldsMore(String fields, int count) {
    return 'Заповніть: $fields і ще $count.';
  }

  @override
  String statementFormOtherCurrency(String currency) {
    return 'Усі рядки в іншій валюті. Рахунок — у $currency.';
  }

  @override
  String get statementCurrencies => 'У файлі кілька стовпців із валютою';

  @override
  String statementCurrenciesText(String currency) {
    return 'Виберіть стовпець із сумами в $currency, валюті рахунку, і стовпець із валютою цих сум.';
  }

  @override
  String get statementFormMore => 'Додатково';

  @override
  String get statementPageWide =>
      'Таблиця ширша за екран: посуньте її вбік, щоб побачити решту.';

  @override
  String get statementFieldBalanceSeen =>
      'Схоже, у файлі є стовпець залишку. З ним застосунок помічає рядки, у яких з’їхали клітинки.';

  @override
  String get statementFieldNoFile =>
      'Щоб змінити стовпці, виберіть файл для прикладу.';

  @override
  String get statementFieldHeaderHint =>
      'Цей текст збережеться на сервері й потрапить у вивантажений файл. Виберіть рядок із назвами стовпців, а не з вашим іменем або номером.';

  @override
  String get statementHeaderOwn =>
      'Перевірте, чи немає тут вашого імені або номера рахунку';

  @override
  String statementHeaderOwnText(String none) {
    return 'Якщо рядка з назвами стовпців немає, виберіть «$none».';
  }

  @override
  String get archive => 'Архів';

  @override
  String get archiveAction => 'В архів';

  @override
  String get archiveRestore => 'Відновити';

  @override
  String get archiveEmpty => 'В архіві нічого немає';

  @override
  String archivedOn(String day) {
    return 'В архіві з $day';
  }

  @override
  String get archivedAlready => 'В архіві';

  @override
  String get accountsArchived => 'Рахунки в архіві';

  @override
  String get accountsArchivedText =>
      'Вони не враховуються в підрахунках. Відновлений рахунок знову враховується з останнім залишком: введіть той, що на ньому зараз. Якщо для нього читався застосунок банку, виберіть для застосунку рахунок заново.';

  @override
  String accountRestoreEffect(String effect) {
    return 'Якщо відновити: $effect';
  }

  @override
  String get accountRestoreBesides =>
      'Тут враховано і блокування на рахунку, і ваші відповіді, поки він був в архіві.';

  @override
  String get accountRestoreFirst => 'Спочатку відновіть рахунок';

  @override
  String get accountRestore => 'Відновити рахунок';

  @override
  String get accountRestored =>
      'Рахунок знову враховується. Перевірте його залишок';

  @override
  String get paidArchived => 'Спочатку відновіть рахунок';

  @override
  String get paidArchivedText =>
      'Платіж сплачено з рахунку, який зараз в архіві. Поки рахунок не відновлено, платіж залишається сплаченим.';

  @override
  String accountArchiveNamed(String name) {
    return 'Прибрати в архів $name';
  }

  @override
  String get accountArchiveTitle => 'Прибрати рахунок в архів?';

  @override
  String get accountArchiveInstead => 'Прибрати рахунок в архів';

  @override
  String get accountArchiveBack => 'Повернутися до рахунку';

  @override
  String get accountArchiveNotYet =>
      'Цей рахунок поки не можна прибрати в архів';

  @override
  String get accountArchiveFirst =>
      'Спочатку змініть ось це: виберіть інший рахунок. Правила переказів можна й видалити, а скарбнички прибрати в архів.';

  @override
  String get accountArchiveNoOther =>
      'Спочатку змініть ось це. Іншого рахунку такого типу немає: додайте його. Правила переказів можна й видалити, а скарбнички прибрати в архів.';

  @override
  String get accountUsePayment => 'обов’язковий платіж';

  @override
  String accountUseMoves(String day) {
    return 'інший рахунок з $day';
  }

  @override
  String get accountArchiveHolds =>
      'Блокування на цьому рахунку більше не враховуватимуться';

  @override
  String accountArchiveWithHolds(String effect) {
    return 'З урахуванням блокувань на цьому рахунку: $effect';
  }

  @override
  String accountArchiveBalance(String amount) {
    return 'Залишок $amount більше не враховуватиметься';
  }

  @override
  String get accountArchiveLast =>
      'Іншого повсякденного рахунку немає: «можна витратити» не буде з чого рахувати';

  @override
  String get accountArchiveHistory =>
      'Історія залишиться. Те, що чекає на розбір, можна розібрати, але відповіді врахуються, лише коли рахунок буде відновлено.';

  @override
  String accountArchiveApps(String apps) {
    return 'Нові сповіщення ($apps) чекатимуть на розбір, поки ви не виберете для них інший рахунок.';
  }

  @override
  String get accountArchived => 'Рахунок в архіві';

  @override
  String canSpendLower(String amount) {
    return '«Можна витратити» і прогноз стануть меншими на $amount.';
  }

  @override
  String canSpendHigher(String amount) {
    return '«Можна витратити» і прогноз стануть більшими на $amount.';
  }

  @override
  String get canSpendSame => '«Можна витратити» не зміниться.';

  @override
  String historyArchivedBalance(String amount) {
    return 'Історія залишається. Останній залишок: $amount, він знову враховуватиметься, якщо відновити рахунок.';
  }

  @override
  String get potsArchived => 'Скарбнички в архіві';

  @override
  String potsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count скарбнички',
      many: '$count скарбничок',
      few: '$count скарбнички',
      one: '$count скарбничка',
    );
    return '$_temp0';
  }

  @override
  String get potBackEmpty =>
      'Відновлена скарбничка починає з 0,00: гроші не повернуться. Внески знову з’являться в плані.';

  @override
  String potArchivedTo(String amount, String name) {
    return '$amount: перенесено в «$name»';
  }

  @override
  String potArchivedReleased(String amount) {
    return '$amount: більше не відкладено';
  }

  @override
  String get potRestored => 'Скарбничка знову в плані, у ній 0,00';

  @override
  String get potRestoredElsewhere =>
      'Інший пристрій уже відновив цю скарбничку. Рахунок вказано на її сторінці';

  @override
  String potRestoredOn(String account) {
    return 'Скарбничка знову в плані, на рахунку «$account»';
  }

  @override
  String get potRestoreTitle => 'Відновити скарбничку?';

  @override
  String get potRestoreAccount =>
      'Рахунок, на якому вона була, більше не використовується. Виберіть, де відкладати тепер.';

  @override
  String potMoved(String from, String to) {
    return 'Перенесення накопиченого: з «$from» у «$to»';
  }

  @override
  String get potReleased => 'Більше не відкладено';

  @override
  String potMoveAmount(String amount) {
    return 'У ній $amount';
  }

  @override
  String get potMoveWhere => 'Куди подіти гроші?';

  @override
  String get potMoveRelease => 'Не відкладати';

  @override
  String get potMoveReleaseText =>
      'Гроші залишаться на ощадному рахунку, але більше ні на що не будуть відкладені. «Можна витратити» не зміниться.';

  @override
  String potMoveBank(String from, String to) {
    return 'Самі гроші поки на рахунку «$from». Перекажіть їх на «$to» у банку.';
  }

  @override
  String get potMoveMissing => 'Виберіть, куди подіти гроші.';

  @override
  String get potCloseLaterEmpty =>
      'Пізніше її можна відновити, але почне вона з 0,00: гроші не повернуться.';

  @override
  String get potCloseGoneText => 'Гроші вдруге не переносилися.';

  @override
  String get potDeleteFinal =>
      'Повернути її не можна. Видалення можна лише скасувати в історії плану, поки не почався наступний період, і гроші не повернуться. Якщо скарбничка може ще знадобитися, краще приберіть її в архів.';

  @override
  String get potDeleteRules => 'Правила переказу в неї перестануть діяти.';

  @override
  String get potDeleteClosed =>
      'У закритих періодах скарбничка залишиться. Її операції залишаться в історії рахунку, але скасувати, змінити або видалити їх уже не вдасться.';

  @override
  String get cushionStays =>
      'Подушку не можна видалити, якщо в неї вже надходили гроші або з неї брали.';

  @override
  String get dataTitle => 'Дані й обліковий запис';

  @override
  String get dataYours => 'Ваші дані';

  @override
  String get dataExportText =>
      'Один файл JSON, у якому все: рахунки, операції, план і його історія. Він відкривається без застосунку. Текстів сповіщень у ньому немає: вони лише на телефоні. Записів, які ще не надіслано на сервер, у ньому теж немає.';

  @override
  String get dataExportRunning => 'Збираємо дані';

  @override
  String get dataExportRunningText =>
      'Файл збережеться на цьому пристрої. Не виходьте з цього екрана, інакше файлу не буде.';

  @override
  String get dataExportCancel => 'Скасувати';

  @override
  String get dataDelete => 'Видалити обліковий запис';

  @override
  String get dataDeleteTitle => 'Видалити обліковий запис?';

  @override
  String get dataDeleteForGood => 'Скасувати це не можна';

  @override
  String get dataDeleteText =>
      'Із сервера видалиться все: рахунки, операції, план, накопичення та їхня історія. Спільний облік залишиться у співплатників, ваше ім’я в ньому зміниться на «видалений обліковий запис». Резервні копії сервера зберігають дані ще до 15 днів.';

  @override
  String get dataDeleteExport => 'Спочатку зберегти дані';

  @override
  String get dataDeleteWrong =>
      'Неправильний пароль. Обліковий запис не видалено.';

  @override
  String get dataDeleteUnconfirmed =>
      'Можливо, обліковий запис уже видалено. Перевірте з’єднання і повторіть: якщо це так, ви вийдете із застосунку на цьому пристрої.';

  @override
  String get dataDeleteDevices =>
      'На всіх ваших пристроях ви вийдете із застосунку, і дані з них видаляться, щойно з’явиться з’єднання. Записи, які ще не надіслано, зникнуть. Якщо якийсь пристрій уже показує екран входу, дані на ньому залишаться. Щоб видалити і їх, увійдіть на ньому до видалення облікового запису.';

  @override
  String get dataEntryText => 'Зберегти у файл, вийти, видалити';

  @override
  String get dataExportBusy => 'Сервер готує інший файл. Повторіть за хвилину.';

  @override
  String get dataExportInBrowser =>
      'Файл передано браузеру, перевірте завантаження';

  @override
  String dataExportUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'У файлі не буде $count ненадісланого запису',
      many: 'У файлі не буде $count ненадісланих записів',
      few: 'У файлі не буде $count ненадісланих записів',
      one: 'У файлі не буде $count ненадісланого запису',
    );
    return '$_temp0';
  }

  @override
  String get dataDeleted => 'Обліковий запис видалено';

  @override
  String get dataDeletedText => 'Копії на сервері зберігаються ще до 15 днів.';

  @override
  String get serverTooOld => 'Сервер цього ще не вміє';

  @override
  String get serverTooOldText =>
      'Спочатку потрібно оновити сервер. Нічого не змінилося.';

  @override
  String get debts => 'Борги';

  @override
  String get debtsText => 'З людьми поза застосунком';

  @override
  String get debtsEmpty => 'Боргів поки немає';

  @override
  String get debtsEmptyText =>
      'Додайте людину, потім запишіть, хто кому дав у борг.';

  @override
  String get debtsAddPerson => 'Додати людину';

  @override
  String get debtsToMe => 'Вам винні';

  @override
  String get debtsByMe => 'Ви винні';

  @override
  String debtsToMeSum(String amount) {
    return 'вам винні $amount';
  }

  @override
  String debtsByMeSum(String amount) {
    return 'ви винні $amount';
  }

  @override
  String get debtsClosed => 'Закриті';

  @override
  String get debtsClosedText => 'Тут ніхто нікому не винен.';

  @override
  String debtsPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count людини',
      many: '$count людей',
      few: '$count людини',
      one: '$count людина',
    );
    return '$_temp0';
  }

  @override
  String get debtsNoRecords => 'Записів поки немає';

  @override
  String get debtsRecord => 'Записати борг';

  @override
  String debtExpectedBy(String day) {
    return 'повернуть до $day';
  }

  @override
  String debtGiveBackBy(String day) {
    return 'повернути до $day';
  }

  @override
  String debtOverdueSince(String day) {
    return 'прострочено з $day';
  }

  @override
  String get debtNoDate => 'без терміну';

  @override
  String debtPartOf(String amount, String when) {
    return '$amount $when';
  }

  @override
  String get debtOwesMe => 'Борг вам';

  @override
  String get debtIOwe => 'Ваш борг';

  @override
  String get debtSettled => 'Боргів немає';

  @override
  String debtClosedOn(String day) {
    return 'Закрито $day';
  }

  @override
  String get debtInForecast =>
      'Враховано в прогнозі, але не в «можна витратити».';

  @override
  String get debtOutOfForecast =>
      'Повернення немає в прогнозі, поки ви не задасте новий термін.';

  @override
  String get debtInCanSpend => 'Віднято від «можна витратити».';

  @override
  String get debtNotYetInCanSpend =>
      'Враховано в прогнозі, але в «можна витратити» ще ні.';

  @override
  String get debtNotInForecast =>
      'У прогнозі цього немає, поки не задано термін.';

  @override
  String get debtSetNewDate => 'Задати новий термін';

  @override
  String get debtSetDate => 'Задати термін';

  @override
  String get debtChangeDate => 'Змінити термін';

  @override
  String get debtLent => 'Ви дали в борг';

  @override
  String get debtBorrowed => 'Ви взяли в борг';

  @override
  String get debtReturnedToMe => 'Вам повернули';

  @override
  String get debtReturnedByMe => 'Ви повернули';

  @override
  String get debtRecordRepayment => 'Записати повернення';

  @override
  String get debtRecordMore => 'Новий борг';

  @override
  String get debtRecordAgain => 'Новий борг';

  @override
  String get debtNew => 'Новий запис';

  @override
  String get debtRepayment => 'Повернення';

  @override
  String get debtEdit => 'Змінити запис';

  @override
  String debtEditNamed(String record) {
    return 'Змінити, $record';
  }

  @override
  String get debtWhat => 'Що сталося';

  @override
  String get debtWho => 'З ким';

  @override
  String get debtWhoMissing => 'Виберіть, з ким.';

  @override
  String get debtSomeoneNew => 'Нова людина';

  @override
  String get debtBackToMe => 'Коли повернуть, якщо відомо';

  @override
  String get debtBackByMe => 'Коли повернути, якщо відомо';

  @override
  String get debtRemoveDate => 'Прибрати термін';

  @override
  String get debtToAccount => 'На рахунок';

  @override
  String get debtFromAccount => 'З рахунку';

  @override
  String get debtNoAccount => 'Без рахунку';

  @override
  String get debtNoAccountNote =>
      'Готівка або до застосунку: залишки не змінюються';

  @override
  String get debtRecordAction => 'Записати';

  @override
  String debtRecordAmount(String amount) {
    return 'Записати $amount';
  }

  @override
  String get debtFuture => 'Цей день ще не настав.';

  @override
  String get debtFutureMissing => 'Виберіть сьогодні або раніший день.';

  @override
  String debtOpposite(String amount) {
    return 'Різниця $amount стане боргом у зворотний бік';
  }

  @override
  String debtOppositeByMe(String name, String amount) {
    return 'Після цього ваш борг ($name) становитиме $amount.';
  }

  @override
  String debtOppositeToMe(String name, String amount) {
    return 'Після цього борг вам ($name) становитиме $amount.';
  }

  @override
  String debtNamedToMe(String name) {
    return '$name: борг вам';
  }

  @override
  String debtNamedByMe(String name) {
    return '$name: ваш борг';
  }

  @override
  String debtOwesAmount(String who, String amount) {
    return '$who: $amount';
  }

  @override
  String get debtSaved => 'Записано';

  @override
  String get debtLeaveWarning => 'Можливо, запис уже збережено';

  @override
  String get debtLeaveWarningText =>
      'Перевірте борги, коли з’явиться з’єднання.';

  @override
  String get debtPersonGone => 'Цю людину видалено або вона в архіві.';

  @override
  String get debtOfTransaction => 'Борг або повернення';

  @override
  String get debtOfTransactionNote => 'Дано, взято в борг або повернено';

  @override
  String get debtCorrect => 'Виправити суму, дату або рахунок';

  @override
  String get debtInArchive =>
      'Рахунок цієї операції в архіві: щоб видалити запис або змінити призначення, відновіть рахунок';

  @override
  String get debtModuleOff =>
      'Модуль «Борги» вимкнено: щоб змінити, що це було, увімкніть його в налаштуваннях';

  @override
  String get debtOffDeleted => 'Борг за нею в модулі «Борги» теж видалиться.';

  @override
  String get debtOffFollows => 'Сума боргу в модулі «Борги» теж зміниться.';

  @override
  String get debtOffStaysApart =>
      'Борг за другою операцією залишиться в модулі «Борги», але вже без неї.';

  @override
  String get debtRefused => 'Не вдалося зберегти борг';

  @override
  String get debtRefusedText =>
      'Людина, рахунок або операція відтоді змінилися. Поверніться й подивіться знову.';

  @override
  String get debtDelete => 'Видалити запис';

  @override
  String get debtDeleteTitle => 'Видалити запис?';

  @override
  String get debtDeleteReview => 'Операція залишиться й чекатиме в розборі.';

  @override
  String get debtDeleteEveryday =>
      'Операція залишиться як повсякденна витрата.';

  @override
  String get debtDeleteIncome => 'Операція залишиться як звичайне надходження.';

  @override
  String get debtDeleteCash =>
      'Він не пов’язаний з операцією: залишки не змінюються.';

  @override
  String get debtDeleted => 'Запис видалено';

  @override
  String get personAddTitle => 'Хто це?';

  @override
  String get personName => 'Ім’я або прізвисько';

  @override
  String get personNameHint => 'Бачите лише ви.';

  @override
  String get personNameMissing => 'Введіть ім’я.';

  @override
  String get personAdd => 'Додати';

  @override
  String get personUnconfirmed =>
      'Можливо, людину вже додано. Повторіть, щоб дізнатися: двічі вона не додасться.';

  @override
  String get personLeaveWarning => 'Можливо, людину вже додано';

  @override
  String get personRename => 'Змінити ім’я';

  @override
  String get personArchiveTitle => 'Прибрати людину в архів?';

  @override
  String personArchiveBalance(String amount) {
    return 'Борг $amount більше не враховуватиметься';
  }

  @override
  String get personArchiveToMe => 'Його не буде в списку, сумах і прогнозі.';

  @override
  String get personArchiveByMe =>
      'Його не буде в списку, сумах, «можна витратити» і прогнозі.';

  @override
  String get personArchiveText =>
      'Записи залишаться. Людину можна відновити пізніше.';

  @override
  String get personArchived => 'Людина в архіві';

  @override
  String get personArchivedText =>
      'Борг не враховується в підрахунках. Відновіть людину, щоб щось записати або змінити.';

  @override
  String get personRestored => 'Людину відновлено';

  @override
  String get personOnlyArchive =>
      'Людину із записами можна лише прибрати в архів: історія збережеться.';

  @override
  String get personDeleteTitle => 'Видалити людину?';

  @override
  String get personDeleteText => 'Записів про борги з цією людиною немає.';

  @override
  String get personHasRecords => 'Є записи про борги';

  @override
  String get personHasRecordsText =>
      'Історія зникла б. Приберіть людину в архів.';

  @override
  String get personDeleted => 'Людину видалено';

  @override
  String get personGone => 'Цієї людини тут більше немає';

  @override
  String get peopleArchived => 'Люди в архіві';

  @override
  String get peopleArchivedText =>
      'Їхні борги не враховуються в підрахунках. Борги відновленої людини знову враховуються.';

  @override
  String get transactionDebt => 'борг або повернення';

  @override
  String get cancelledDebt => 'Запис про борг видалено.';

  @override
  String debtLinked(String kind, String name) {
    return '$kind: $name';
  }

  @override
  String debtLinkedAmount(String debt, String amount) {
    return '$debt, $amount';
  }

  @override
  String debtPersonInArchive(String name) {
    return '$name в архіві: щоб змінити цей борг, відновіть людину';
  }

  @override
  String debtPersonArchived(String name) {
    return '$name тепер в архіві';
  }

  @override
  String get debtPersonArchivedText =>
      'Поки людина в архіві, записати нічого не можна.';

  @override
  String debtPersonDeleted(String name) {
    return '$name: цієї людини тут більше немає';
  }

  @override
  String get debtPersonDeletedText =>
      'Людину видалили. Записати тут нічого не можна.';

  @override
  String get debtOtherAnswer => 'Якщо це було інше';

  @override
  String debtNamedAmount(String named, String amount) {
    return '$named $amount';
  }

  @override
  String debtUndoDeletes(String name) {
    return 'Борг: $name. «Скасувати» видалить запис.';
  }

  @override
  String debtStays(String kind, String name) {
    return 'Запис «$kind» ($name) залишиться.';
  }

  @override
  String debtStaysApart(String kind, String name) {
    return 'Запис «$kind» ($name) залишиться, без операції.';
  }

  @override
  String get personRestoreFirst => 'Спочатку відновіть людину';

  @override
  String debtEitherInArchive(String name) {
    return 'В архіві тепер рахунок цієї операції або $name';
  }

  @override
  String get effectDebtGone => 'Запис про борг видалиться.';

  @override
  String get breakdownDebts => 'Ваші борги';

  @override
  String payoutDebtToMe(String name, String day) {
    return '$name: повернення вам, $day';
  }

  @override
  String payoutDebtByMe(String name, String day) {
    return '$name: ваше повернення, $day';
  }

  @override
  String get modules => 'Модулі';

  @override
  String get modulesDebtsText => 'Хто кому винен, з людьми поза застосунком';

  @override
  String get modulesOffText =>
      'Вимкнений модуль приховує свої дані, але не видаляє їх. Борги тоді не входять у «можна витратити» і прогноз. Друга валюта в них не входить, навіть коли ввімкнена.';

  @override
  String moduleOff(String module) {
    return 'Модуль «$module» вимкнено';
  }

  @override
  String get moduleOffText =>
      'Його вимкнули на іншому пристрої. Дані не видалено: щоб продовжити, увімкніть його в налаштуваннях.';

  @override
  String get setupModules => 'Додайте те, що потрібно';

  @override
  String get setupModulesText => 'Увімкнути можна й пізніше, у налаштуваннях.';

  @override
  String get secondCurrency => 'Друга валюта';

  @override
  String get secondCurrencyMissing => 'Виберіть другу валюту.';

  @override
  String get secondCurrencyRefused =>
      'У другій валюті є рахунок або спільний облік, тому вона залишається такою, як була.';

  @override
  String get secondCurrencyLocked => 'Її не змінити: у ній уже є рахунок.';

  @override
  String get secondCurrencyHint =>
      'Рахунки в ній ведуться окремо й не перераховуються. Після першого рахунку в ній її не змінити.';

  @override
  String get secondCurrencyFixed => 'У цій валюті є рахунок';

  @override
  String secondCurrencyLedger(String login) {
    return 'У цій валюті облік із $login. Щоб змінити її, розірвіть зв’язок.';
  }

  @override
  String get secondThreshold => 'Велика витрата в другій валюті';

  @override
  String get modulesSecondCurrencyText => 'Окремі рахунки й обмін';

  @override
  String get moduleOffRefusal => 'Цей модуль вимкнено';

  @override
  String get exchange => 'Обмін';

  @override
  String get exchangeEdit => 'Змінити обмін';

  @override
  String get exchangeGave => 'Віддано';

  @override
  String get exchangeReceived => 'Отримано';

  @override
  String get exchangeIsInto => 'У другу валюту';

  @override
  String get exchangeIsFrom => 'З другої валюти';

  @override
  String get exchangeReceivedOn => 'На який рахунок надійшло';

  @override
  String get exchangeAmountReceived => 'Скільки надійшло';

  @override
  String get exchangeGivenFrom => 'З якого рахунку пішло';

  @override
  String get exchangeAmountGiven => 'Скільки пішло';

  @override
  String get exchangeNotRecorded => 'Ще не записано';

  @override
  String get exchangeRate => 'Курс';

  @override
  String get exchangeInto => 'Обмін у другу валюту';

  @override
  String get exchangeFrom => 'Обмін із другої валюти';

  @override
  String get exchangeNeither => 'Це не витрати й не дохід.';

  @override
  String exchangeLineInto(String amount) {
    return 'Обмін у другу валюту: $amount';
  }

  @override
  String exchangeLineFrom(String amount) {
    return 'Обмін із другої валюти: $amount';
  }

  @override
  String get exchangeLineIntoText =>
      'Окремий рядок періоду, а не повсякденна витрата.';

  @override
  String get exchangeLineFromText => 'Окремий рядок періоду, а не дохід.';

  @override
  String get exchangeBothAmounts => 'Введіть обидві фактичні суми.';

  @override
  String get exchangeCheck =>
      'Перевірте обидві суми: курс рахується з них заново.';

  @override
  String get exchangeSave => 'Зберегти обмін';

  @override
  String get exchangeSaveBoth => 'Обидві суми правильні, зберегти';

  @override
  String get exchangeSaved => 'Обмін збережено';

  @override
  String get exchangeNoAccount => 'Для обміну потрібен рахунок у кожній валюті';

  @override
  String get exchangeNoSecondAccount =>
      'Спочатку додайте рахунок у другій валюті.';

  @override
  String get exchangeNoMainAccount =>
      'Спочатку додайте рахунок в основній валюті.';

  @override
  String get exchangeGone => 'Цього обміну більше немає';

  @override
  String get exchangeGoneText =>
      'Його видалили, або одна з його операцій тепер має інше призначення.';

  @override
  String get exchangeRefused => 'Обмін не збережено';

  @override
  String get exchangeRefusedText =>
      'Відтоді змінився рахунок або операція. Поверніться й подивіться ще раз.';

  @override
  String get exchangeLeaveWarning => 'Можливо, обмін уже збережено';

  @override
  String get exchangeSideWaits => 'Одну сторону, можливо, записано двічі';

  @override
  String get exchangeSideWaitsText => 'Спочатку вирішіть це в розборі.';

  @override
  String get accountCurrency => 'Валюта';

  @override
  String accountCurrencyMain(String code) {
    return 'Основна: $code';
  }

  @override
  String accountCurrencySecond(String code) {
    return 'Друга: $code';
  }

  @override
  String get transactionExchange => 'обмін';

  @override
  String get transactionShared => 'спільна витрата';

  @override
  String get transactionSettlement => 'взаєморозрахунок';

  @override
  String get sharesMismatch => 'Сума часток не збігається з витратою';

  @override
  String get pairBroken => 'Зв’язок зі співплатником розірвано';

  @override
  String get pairBrokenText => 'Спільний облік можна лише переглядати.';

  @override
  String exchangeTo(String account) {
    return 'Обмін на рахунок «$account»';
  }

  @override
  String exchangeFromAccount(String account) {
    return 'Обмін із рахунку «$account»';
  }

  @override
  String get exchangeModuleOff =>
      'Модуль «Друга валюта» вимкнено: щоб змінити цей обмін, увімкніть його в налаштуваннях';

  @override
  String get exchangeInArchive =>
      'Один із рахунків в архіві: щоб змінити, що це було, відновіть його';

  @override
  String get exchangeDeleteTitle => 'Видалити обмін?';

  @override
  String get exchangeUndoText =>
      'Обмін розділиться, обидві операції залишаться. Друга чекатиме в розборі, і ця теж, якщо вона велика або вирішувалася там.';

  @override
  String get cancelledExchange =>
      'Обмін розділено, друга його операція чекає в розборі.';

  @override
  String get exchangeRateChanged => 'Курс змінено';

  @override
  String get exchangeOtherAnswerText =>
      'Тоді обмін розділиться, а друга його операція чекатиме в розборі.';

  @override
  String get feedSecondNote =>
      'Залишки цих рахунків не входять у прогноз і в «можна витратити»: вони в іншій валюті, за курсом не перераховуються.';

  @override
  String exchangeLastOn(String day) {
    return 'останній $day';
  }

  @override
  String get accountSecondNote => 'у другій валюті';

  @override
  String get entryBetweenCurrencies =>
      'Між валютами це обмін: відкрийте «Ще», потім «Обмін».';

  @override
  String get sourceAccountHidden =>
      'Рахунок цього застосунку в другій валюті, а її модуль вимкнено. Сповіщення все одно записуються.';

  @override
  String get duplicateExchangeApart =>
      'Тоді обмін із другого запису розділиться, а інша його операція чекатиме в розборі.';

  @override
  String rateUnit(String many, String one) {
    return '$many за 1 $one';
  }

  @override
  String get staleHoldExchange =>
      'Це одна сторона обміну. Якщо банк скасував блокування, обмін розділиться, а друга операція потрапить у розділ «Розбір».';

  @override
  String get staleHoldExchangeOff =>
      'Це одна сторона обміну. Якщо банк скасував блокування, спочатку ввімкніть модуль «Друга валюта» в налаштуваннях.';

  @override
  String get feedNoMainAccount => 'Додайте рахунок в основній валюті';

  @override
  String get feedNoMainAccountText =>
      '«Можна витратити» і прогноз рахуються лише в основній валюті.';

  @override
  String get exchangeUndoSplits =>
      '«Скасувати» розділить обмін: обидві операції залишаться й чекатимуть у розборі.';

  @override
  String get exchangeSideTaken => 'У другої сторони вже інше призначення';

  @override
  String get exchangeSideTakenText =>
      'Це вказали на іншому пристрої. Виберіть іншу операцію або «Ще не записано».';

  @override
  String get exchangeSideTakenAlone =>
      'Це вказали на іншому пристрої. Якщо потрібної операції тут ще немає, виберіть «Ще не записано».';

  @override
  String get exchangeSideMissing =>
      'Виберіть другу сторону або «Ще не записано».';

  @override
  String get sharedExpenses => 'Спільні витрати';

  @override
  String get modulesSharedText => 'Спільний облік з іншою людиною';

  @override
  String get pairsText => 'Співплатники на вашому сервері';

  @override
  String get pairsEmpty => 'Співплатників поки немає';

  @override
  String get pairsEmptyText =>
      'Ви обоє користуєтеся застосунком на одному сервері. Іншій людині видно лише спільний облік.';

  @override
  String get pairsInvite => 'Запросити';

  @override
  String get pairsInviteLogin => 'Логін іншої людини';

  @override
  String get pairsInviteHint =>
      'На тому самому сервері. Великі й малі літери в логіні розрізняються. Щоб відповісти, інша людина має ввімкнути «Спільні витрати» у своїх налаштуваннях.';

  @override
  String get pairsInviteSend => 'Надіслати запрошення';

  @override
  String get pairsInviteSent => 'Запрошення надіслано';

  @override
  String get pairsUserNotFound => 'Користувача не знайдено';

  @override
  String get pairsSelf => 'Це ваш власний логін';

  @override
  String pairsLinked(String login) {
    return 'Ви вже ведете спільні витрати з $login';
  }

  @override
  String pairsAlreadyInvited(String login) {
    return '$login вже запрошує вас: поверніться й дайте відповідь на запрошення';
  }

  @override
  String pairsOtherCurrency(String currency) {
    return 'У цієї людини немає $currency в застосунку. Попросіть додати цю валюту.';
  }

  @override
  String pairsOtherCurrencyChoice(String currency) {
    return 'У цієї людини немає $currency в застосунку. Виберіть іншу валюту або попросіть додати цю.';
  }

  @override
  String pairsOwnCurrency(String currency, String login) {
    return 'У вас немає $currency, а це валюта спільного обліку з $login';
  }

  @override
  String get pairsCurrency => 'Валюта обліку';

  @override
  String pairsLedgerIn(String currency) {
    return 'Облік буде в $currency';
  }

  @override
  String get pairsCurrencyFinal => 'Потім її не змінити.';

  @override
  String get pairsSecond =>
      'Це ваша друга валюта: цей облік не входитиме в повсякденні витрати, прогноз і «можна витратити».';

  @override
  String get pairsAcceptOff => 'Щоб прийняти, увімкніть модуль «Друга валюта»';

  @override
  String pairsInviterCurrency(String login) {
    return '$login більше не може вести облік у цій валюті. Запрошення можна відхилити.';
  }

  @override
  String get pairsChanged => 'Запрошення змінилося, перегляньте його ще раз';

  @override
  String get pairsReceived => 'запрошує вас вести спільні витрати';

  @override
  String get pairsReceivedText =>
      'Іншій людині буде видно лише спільний облік, більше нічого.';

  @override
  String get pairsAccept => 'Прийняти';

  @override
  String get pairsDecline => 'Відхилити';

  @override
  String pairsAccepted(String login) {
    return 'Тепер ви ведете спільні витрати з $login';
  }

  @override
  String get pairsDeclined =>
      'Запрошення відхилено. Якщо передумаєте, запросіть цю людину самі.';

  @override
  String get pairsAnswered => 'Це запрошення більше не чекає на відповідь';

  @override
  String get pairsActive => 'ви пов’язані';

  @override
  String get pairsBroken => 'зв’язок розірвано';

  @override
  String get pairsDeletedAccount => 'Видалений обліковий запис';

  @override
  String pairsSentOn(String day) {
    return 'запрошення надіслано $day';
  }

  @override
  String get pairsDeclinedMark => 'відхилено';

  @override
  String get pairsInviteAgain => 'Запросити знову';

  @override
  String pairsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count запрошення чекають на відповідь',
      many: '$count запрошень чекають на відповідь',
      few: '$count запрошення чекають на відповідь',
      one: '$count запрошення чекає на відповідь',
    );
    return '$_temp0';
  }

  @override
  String pairsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count співплатника',
      many: '$count співплатників',
      few: '$count співплатники',
      one: '$count співплатник',
    );
    return '$_temp0';
  }

  @override
  String pairsAlreadyInvitedHere(String login) {
    return '$login вже запрошує вас: дайте відповідь на запрошення в цьому списку';
  }

  @override
  String get pairsOtherCurrencyText =>
      'Додайте її другою валютою в налаштуваннях або відхиліть запрошення.';

  @override
  String pairsAgainGone(String currency) {
    return 'У вас більше немає $currency в застосунку.';
  }

  @override
  String get pairsInviteOther =>
      'Щоб запросити в іншій валюті, натисніть «Запросити» внизу.';

  @override
  String pairsSecondFixed(String currency) {
    return 'Ваша друга валюта $currency, і її не змінити: у ній є рахунок або спільний облік. Запрошення можна відхилити.';
  }

  @override
  String pairsSentWaiting(String day) {
    return 'чекає на відповідь, надіслано $day';
  }

  @override
  String get modulesOffShared => 'У співплатників спільний облік залишається.';

  @override
  String pairsInvitesYou(String login) {
    return '$login запрошує вас';
  }

  @override
  String get pairsTurnOn => 'Увімкніть, щоб відповісти';

  @override
  String get pairsAnswer => 'Відповісти';

  @override
  String get pairsInvitationOff =>
      'Запрошення до спільних витрат: увімкніть модуль';

  @override
  String pairsInvitationsOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count запрошення',
      many: '$count запрошень',
      few: '$count запрошення',
      one: '$count запрошення',
    );
    return '$_temp0 до спільних витрат: увімкніть модуль';
  }

  @override
  String get ledgerText => 'Спільний облік';

  @override
  String get ledgerNotInCanSpend => 'Не входить у «можна витратити»';

  @override
  String get ledgerSecond =>
      'Не входить у повсякденні витрати, прогноз і «можна витратити».';

  @override
  String get ledgerHidden =>
      'Цей облік у другій валюті: увімкніть модуль, щоб побачити його';

  @override
  String get ledgerBalance => 'Баланс';

  @override
  String get ledgerEmpty => 'Спільних витрат поки немає';

  @override
  String get ledgerEmptyText => 'Запишіть першу: її побачите ви обоє.';

  @override
  String get ledgerRecords => 'Записи';

  @override
  String get ledgerEarlier => 'Показати раніші записи';

  @override
  String get ledgerRecordExpense => 'Записати витрату';

  @override
  String get ledgerSettleUp => 'Розрахуватися';

  @override
  String get ledgerSharesAndLink => 'Частки й зв’язок';

  @override
  String get ledgerYouPaid => 'Ви заплатили';

  @override
  String ledgerTheyPaid(String name) {
    return '$name: оплата';
  }

  @override
  String ledgerYouGave(String name) {
    return 'Ви віддали $name';
  }

  @override
  String ledgerTheyGave(String name) {
    return 'Ви отримали від $name';
  }

  @override
  String ledgerDeletedTitle(String record) {
    return '$record, видалено';
  }

  @override
  String ledgerDeletedBy(String name, String when) {
    return '$name: видалення, $when';
  }

  @override
  String ledgerDeletedByYou(String when) {
    return 'Ви видалили, $when';
  }

  @override
  String ledgerChangedBy(String name, String when) {
    return '$name: зміна, $when';
  }

  @override
  String ledgerChangedByYou(String when) {
    return 'Ви змінили, $when';
  }

  @override
  String get ledgerSharedEqually => 'порівну';

  @override
  String ledgerSharedOwn(String share) {
    return 'ваша частка $share';
  }

  @override
  String ledgerBalanceBecame(String amount) {
    return 'Новий баланс: $amount';
  }

  @override
  String ledgerWith(String name) {
    return 'Разом із $name';
  }

  @override
  String ledgerSharedWith(String name) {
    return 'Спільна витрата з $name';
  }

  @override
  String ledgerOfIt(String owes) {
    return '$owes із цієї суми';
  }

  @override
  String get ledgerYourShare => 'Ваша частка';

  @override
  String ledgerShareOf(String name) {
    return '$name: частка';
  }

  @override
  String get ledgerYou => 'Ви';

  @override
  String get ledgerExpense => 'Спільна витрата';

  @override
  String get ledgerSettlement => 'Взаєморозрахунок';

  @override
  String get ledgerWhatFor => 'За що, якщо хочете';

  @override
  String get ledgerWhatForLong => 'Цей текст задовгий.';

  @override
  String get ledgerWhoPaid => 'Хто заплатив';

  @override
  String get ledgerWhoGave => 'Хто віддав гроші';

  @override
  String get ledgerShares => 'Частки';

  @override
  String get ledgerEqual => 'Порівну';

  @override
  String get ledgerPercent => 'Відсотки';

  @override
  String get ledgerAmounts => 'Суми';

  @override
  String ledgerPercentOf(String name) {
    return '$name, %';
  }

  @override
  String ledgerPercentText(String name, String percent) {
    return '$name: $percent%';
  }

  @override
  String ledgerMismatch(String shares, String amount) {
    return 'Частки — $shares, витрата — $amount';
  }

  @override
  String ledgerShareOutMore(String amount) {
    return 'Розподіліть ще $amount.';
  }

  @override
  String ledgerShareOutLess(String amount) {
    return 'Зменште частки на $amount.';
  }

  @override
  String get ledgerPercentMissing => 'Введіть цілий відсоток від 0 до 100.';

  @override
  String get ledgerSharesMissing => 'Введіть обидві частки.';

  @override
  String ledgerPartnerSees(String name) {
    return '$name побачить зміну';
  }

  @override
  String get ledgerHistoryKeeps =>
      'В історії залишиться, хто, що й коли змінив.';

  @override
  String ledgerWas(String amount) {
    return 'було $amount';
  }

  @override
  String ledgerTransactionStays(String amount) {
    return 'Ваша операція не зміниться: $amount.';
  }

  @override
  String get ledgerPayerDetaches =>
      'Ваша операція більше не належатиме до цього запису.';

  @override
  String get ledgerChangedMeanwhile =>
      'Запис змінили, поки він був відкритий тут';

  @override
  String get ledgerChangedMeanwhileText =>
      'Збережеться лише те, що ви зміните тут. Решта залишиться такою, як в обліку, а не як на цьому екрані.';

  @override
  String get ledgerRecordDeleted => 'Цей запис видалено';

  @override
  String get ledgerRecordDeletedText =>
      'Він залишається в історії й не враховується.';

  @override
  String get ledgerRecordGone => 'Цього запису тут більше немає';

  @override
  String get ledgerGone => 'Цього обліку тут більше немає';

  @override
  String get ledgerUsualShares => 'Звичайні частки';

  @override
  String get ledgerUsualSharesNote =>
      'Для нових записів. Попередні не зміняться.';

  @override
  String get ledgerUsualSharesSaved => 'Звичайні частки збережено';

  @override
  String get ledgerBreak => 'Розірвати зв’язок';

  @override
  String ledgerBreakTitle(String name) {
    return 'Розірвати зв’язок із $name?';
  }

  @override
  String get ledgerBreakText =>
      'Нові записи стануть неможливими. Історію та підсумковий баланс і далі бачитимете ви обоє.';

  @override
  String get ledgerBreakFinal =>
      'Скасувати це не можна: нове запрошення почне новий облік.';

  @override
  String get ledgerBroken => 'Зв’язок розірвано';

  @override
  String get ledgerBrokenText =>
      'Історія залишається у вас обох, нові записи неможливі.';

  @override
  String get ledgerAccountDeletedText =>
      'Цей обліковий запис видалили. Історія залишається у вас, нові записи неможливі.';

  @override
  String get ledgerReadOnly => 'Лише перегляд';

  @override
  String get ledgerFinalBalance => 'Підсумковий баланс';

  @override
  String get ledgerSettlementNote => 'Не дохід і не витрата';

  @override
  String get ledgerSettlementNoteText => 'Змінюється лише спільний баланс.';

  @override
  String get ledgerRecordSettlement => 'Записати розрахунок';

  @override
  String get ledgerYourTransaction => 'Ваша операція';

  @override
  String ledgerDeleteSeen(String name) {
    return '$name побачить в історії, що ви видалили запис.';
  }

  @override
  String get ledgerDeleteNoTransaction =>
      'Ваших операцій за ним немає: ваші залишки не зміняться.';

  @override
  String get ledgerRefused => 'Не вдалося зберегти запис';

  @override
  String get ledgerRefusedText =>
      'Запис, рахунок або операція відтоді змінилися. Поверніться й подивіться знову.';

  @override
  String get ledgerLeaveText =>
      'Перевірте спільний облік, коли з’явиться з’єднання.';

  @override
  String get ledgerExpenseOption => 'Оплачено за вас обох';

  @override
  String get ledgerSettlementOption => 'Зі співплатником';

  @override
  String get ledgerWithWhom => 'З ким';

  @override
  String get ledgerWhomMissing => 'Виберіть співплатника.';

  @override
  String get ledgerWhomGone => 'Зв’язок із цим співплатником розірвано.';

  @override
  String get ledgerThere => 'Уже є в обліку';

  @override
  String ledgerThereNote(String name, String when) {
    return '$name: запис, $when';
  }

  @override
  String get ledgerThereGone =>
      'Виберіть знову: вибраний запис більше не підходить.';

  @override
  String ledgerDiffer(String transaction, String record) {
    return 'Суми відрізняються: ваша операція — $transaction, запис — $record';
  }

  @override
  String get ledgerDifferText => 'Обидві залишаться як є.';

  @override
  String get ledgerLink => 'Пов’язати із записом';

  @override
  String get ledgerEffectGone => 'Запис у спільному обліку теж видалиться.';

  @override
  String get ledgerEffectStays => 'Запис у спільному обліку залишиться як є.';

  @override
  String get ledgerMayFollow =>
      'Запис у спільному обліку змінюється разом з операцією, лише якщо його зроблено з неї.';

  @override
  String ledgerEffectBelow(String name, String amount) {
    return '$name: частка $amount. Спільна витрата не може бути меншою: спочатку змініть частки в обліку.';
  }

  @override
  String get ledgerOffDeleted =>
      'Запис про неї в модулі «Спільні витрати» теж видалиться.';

  @override
  String get ledgerOffFollows =>
      'Запис про неї в модулі «Спільні витрати» теж зміниться.';

  @override
  String get ledgerModuleOff =>
      'Модуль «Спільні витрати» вимкнено: щоб змінити, що це було, увімкніть його в налаштуваннях';

  @override
  String ledgerBrokenPurpose(String name) {
    return 'Зв’язок із $name розірвано: змінити, що це було, не можна';
  }

  @override
  String get ledgerCancelledGone => 'Запис у спільному обліку видалено.';

  @override
  String get ledgerCancelledStays =>
      'Запис залишився у спільному обліку, без цієї операції.';

  @override
  String ledgerUndoDeletes(String name) {
    return 'Спільний облік із $name. «Скасувати» видалить запис.';
  }

  @override
  String ledgerUndoKeeps(String name) {
    return 'Спільний облік із $name. «Скасувати» залишить запис.';
  }

  @override
  String get ledgerStaleHold =>
      'Якщо банк скасував блокування, запис про нього у спільному обліку теж видалиться.';

  @override
  String get ledgerStaleHoldStays =>
      'Якщо банк скасував блокування, запис у спільному обліку залишиться як є.';

  @override
  String get ledgerStaleHoldOff =>
      'Якщо банк скасував блокування, запис про нього в модулі «Спільні витрати» теж видалиться.';

  @override
  String get ledgerStaysApart =>
      'Запис про другу залишиться у спільному обліку, але вже без неї.';

  @override
  String get ledgerOneGoes =>
      'Обидві є в одному спільному обліку: запис про другу видалиться.';

  @override
  String get ledgerOwesYou => 'борг вам';

  @override
  String get ledgerYouOwe => 'ваш борг';

  @override
  String get ledgerSettled => 'боргів немає';

  @override
  String get ledgerSharesChanged => 'Частки змінено';

  @override
  String get ledgerPayerChanged => 'Змінено, хто заплатив';

  @override
  String get ledgerDayChanged => 'День змінено';

  @override
  String get ledgerWhatForChanged => 'Змінено «За що»';

  @override
  String get ledgerNothingSaid => 'не вказано';

  @override
  String get ledgerMade => 'Записано';

  @override
  String get ledgerWhoGaveMissing => 'Виберіть, хто віддав гроші.';

  @override
  String get ledgerThereMissing => 'Виберіть запис або «Новий запис».';

  @override
  String get ledgerNoTransaction => 'Вашої операції тут немає';

  @override
  String get ledgerPartnerSeesNot => 'Операцію та рахунок бачите лише ви.';

  @override
  String get ledgerUsualSharesNotSaved => 'Звичайні частки не збережено';

  @override
  String get ledgerUsualSharesNotSavedText =>
      'Те, що ви вибрали, буде втрачено.';

  @override
  String get ledgerDeletedPurpose =>
      'Обліковий запис співплатника видалено: змінити, що це було, не можна';

  @override
  String get ledgerThereMore => 'Показати ще';

  @override
  String get ledgerThereChoose => 'Вибрати запис з обліку';

  @override
  String ledgerNow(String values) {
    return 'Зараз: $values';
  }

  @override
  String get ledgerNowNoWhatFor => 'без «За що»';

  @override
  String ledgerNoAccountShare(String name) {
    return 'Залишки не зміняться, повсякденні витрати зменшаться на частку $name';
  }

  @override
  String ledgerNoAccountShareOf(String amount, String name) {
    return 'Залишки не зміняться, повсякденні витрати зменшаться на $amount (частка $name)';
  }

  @override
  String get ledgerNoAccountGave =>
      'Залишки не зміняться, повсякденні витрати зменшаться на цю суму';

  @override
  String ledgerNoAccountGaveOf(String amount) {
    return 'Залишки не зміняться, повсякденні витрати зменшаться на $amount';
  }

  @override
  String get ledgerNoAccountGot =>
      'Залишки не зміняться, повсякденні витрати збільшаться на цю суму';

  @override
  String ledgerNoAccountGotOf(String amount) {
    return 'Залишки не зміняться, повсякденні витрати збільшаться на $amount';
  }

  @override
  String get ledgerFromOtherAccount => 'З рахунку в іншій валюті';

  @override
  String get ledgerToOtherAccount => 'На рахунок в іншій валюті';

  @override
  String ledgerOtherNotLeft(String currency) {
    return 'Повсякденні витрати не зміняться: гроші пішли не з ваших рахунків у $currency. Залишок того рахунку не зміниться: оплату запишіть там окремо.';
  }

  @override
  String ledgerOtherNotCome(String currency) {
    return 'Повсякденні витрати не зміняться: гроші надійшли не на ваші рахунки в $currency. Залишок того рахунку не зміниться: надходження запишіть там окремо.';
  }

  @override
  String get ledgerOtherRecordPayment =>
      'Залишок того рахунку не зміниться: оплату запишіть там окремо.';

  @override
  String get ledgerOtherRecordMoney =>
      'Залишок того рахунку не зміниться: надходження запишіть там окремо.';

  @override
  String get ledgerOnlyYou => 'Це бачите лише ви.';

  @override
  String ledgerPartnerSeesExpense(String name) {
    return '$name побачить суму, день, частки та «За що»';
  }

  @override
  String ledgerPartnerSeesSettlement(String name) {
    return '$name побачить суму й день, а операцію та рахунок — ні.';
  }

  @override
  String ledgerThereNoteOwn(String name, String when) {
    return 'Ваш запис разом із $name, $when';
  }

  @override
  String ledgerLinkHow(String option) {
    return 'Якщо вона є, відкрийте її в розділі «Розбір» або в історії, виберіть «$option», а потім цей запис.';
  }

  @override
  String ledgerUndoneDeleted(String name) {
    return '$name: запис про цю операцію видалено у спільному обліку.';
  }

  @override
  String ledgerUndonePayer(String name) {
    return '$name: у записі про цю операцію виправлено, хто заплатив.';
  }

  @override
  String ledgerEffectAmount(String amount, String name) {
    return 'Сума запису у спільному обліку становитиме $amount, $name побачить зміну.';
  }

  @override
  String ledgerEffectDay(String day, String name) {
    return 'День запису у спільному обліку стане іншим: $day, $name побачить зміну.';
  }

  @override
  String ledgerEffectAmountDay(String amount, String day, String name) {
    return 'День і сума запису у спільному обліку стануть такими: $day, $amount. $name побачить зміну.';
  }

  @override
  String get scenarios => 'Сценарії';

  @override
  String get modulesScenariosText => 'Майбутнє з іншим доходом або витратою';

  @override
  String get scenariosText => 'Сценарії не змінюють план';

  @override
  String scenariosOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сценарію увімкнено',
      many: '$count сценаріїв увімкнено',
      few: '$count сценарії увімкнено',
      one: '$count сценарій увімкнено',
    );
    return '$_temp0';
  }

  @override
  String get scenariosFull => 'Сценаріїв забагато';

  @override
  String get scenariosFullText => 'Видаліть один, щоб додати інший.';

  @override
  String get scenarioEmpty => 'Що буде, якщо працювати менше?';

  @override
  String scenarioEmptyExample(String income, String was, String date) {
    return 'Наприклад, очікуваний дохід з $date не $was, а $income.';
  }

  @override
  String get scenarioEmptyText =>
      'Ви побачите це поверх прогнозу, а план не зміниться.';

  @override
  String get scenarioTry => 'Спробувати приклад';

  @override
  String get scenarioExample => 'Менше роботи';

  @override
  String get scenarioNew => 'Новий сценарій';

  @override
  String get scenario => 'Сценарій';

  @override
  String scenarioLine(String what, String content, String date) {
    return '$what: $content, з $date';
  }

  @override
  String scenarioLineOnce(String what, String content, String date) {
    return '$what: $content, $date';
  }

  @override
  String scenarioLinesMore(int count) {
    return 'Ще змін: $count';
  }

  @override
  String scenarioFrom(String what, String date) {
    return '$what, з $date';
  }

  @override
  String scenarioShort(String name, String amount, String date) {
    return '$name: $date забракне $amount';
  }

  @override
  String get scenarioShortUsual => 'Навіть за звичайного доходу.';

  @override
  String get scenarioShortCautious => 'За обережного доходу.';

  @override
  String get scenarioOnlyShown => 'План і «можна витратити» не змінюються.';

  @override
  String get scenarioShowFeed => 'Показати у стрічці';

  @override
  String get scenarioShown => 'Показано у стрічці';

  @override
  String scenarioShownOf(String name) {
    return 'Показано у стрічці: «$name»';
  }

  @override
  String scenarioTooLarge(String name) {
    return '$name: суми завеликі, їх не порахувати';
  }

  @override
  String get scenarioChanges => 'Зміни';

  @override
  String get scenarioAdd => 'Додати зміну';

  @override
  String get scenarioAddIt => 'Додати зміну';

  @override
  String get scenarioChangesMissing => 'Додайте зміну.';

  @override
  String scenarioChangesFull(int count) {
    return 'У сценарії не більше ніж $count змін.';
  }

  @override
  String get scenarioDeleteChange => 'Видалити зміну';

  @override
  String get scenarioSaveShow => 'Зберегти й показати у стрічці';

  @override
  String get scenarioSaved => 'Сценарій збережено';

  @override
  String get scenarioLeaveWarning => 'Можливо, сценарій уже додано';

  @override
  String get scenarioGone => 'Цього сценарію більше немає';

  @override
  String get scenarioGoneText =>
      'Його або щось із нього видалили на іншому пристрої.';

  @override
  String get scenarioSaveFirst => 'Спочатку збережіть зміни.';

  @override
  String get scenarioTurnOnFirst => 'Спочатку ввімкніть сценарій.';

  @override
  String get scenarioChangesLost => 'Зміни не збережуться';

  @override
  String get scenarioChangesLostText => 'Сценарій залишиться попереднім.';

  @override
  String get scenarioNotAdded => 'Сценарій ще не додано.';

  @override
  String get scenarioNotApplicable => 'незастосовно';

  @override
  String get scenarioItemGone => 'видалено з плану';

  @override
  String scenarioIgnored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Не враховуються $count зміни',
      many: 'Не враховуються $count змін',
      few: 'Не враховуються $count зміни',
      one: 'Не враховується $count зміна',
    );
    return '$_temp0';
  }

  @override
  String scenarioIgnoredText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'У стрічці їх немає, і до плану вони не потраплять.',
      many: 'У стрічці їх немає, і до плану вони не потраплять.',
      few: 'У стрічці їх немає, і до плану вони не потраплять.',
      one: 'У стрічці її немає, і до плану вона не потрапить.',
    );
    return '$_temp0';
  }

  @override
  String get scenarioDelete => 'Видалити сценарій';

  @override
  String get scenarioDeleteTitle => 'Видалити сценарій?';

  @override
  String get scenarioDeleteText => 'План не зміниться';

  @override
  String get scenarioDeleted => 'Сценарій видалено';

  @override
  String get scenarioKind => 'Що зміниться?';

  @override
  String get scenarioIncomeText => 'Інша сума, ставка або години, або 0';

  @override
  String get scenarioNoIncome => 'Без доходу';

  @override
  String get scenarioExpense => 'Нова витрата';

  @override
  String get scenarioExpenseText => 'Один раз або щоперіоду';

  @override
  String get scenarioContribution => 'Внесок';

  @override
  String get scenarioContributionText => 'У скарбничку або подушку';

  @override
  String get scenarioItem => 'Щось у плані';

  @override
  String get scenarioItemText => 'Платіж, подія, повсякденні витрати';

  @override
  String scenarioInPlan(String amount) {
    return 'У плані $amount';
  }

  @override
  String get scenarioNoPots =>
      'У плані немає ні подушки, ні скарбнички без дати.';

  @override
  String get scenarioNoItems =>
      'У плані немає ні платежів, ні подій, ні повсякденних витрат.';

  @override
  String get scenarioWhat => 'Що';

  @override
  String get scenarioWhatMissing => 'Виберіть, що зміниться.';

  @override
  String get scenarioBecomes => 'Стане';

  @override
  String get scenarioZero => '0 — зовсім без цього.';

  @override
  String get scenarioApply => 'Застосувати сценарій';

  @override
  String get scenarioApplyTitle => 'Застосувати сценарій?';

  @override
  String get scenarioApplyText => 'План зміниться';

  @override
  String get scenarioApplyNothing => 'Застосовувати нічого.';

  @override
  String get scenarioChanged => 'Сценарій змінився, перевірте список';

  @override
  String get scenarioCheckFirst => 'Спочатку перевірте список.';

  @override
  String get scenarioChecked => 'Список правильний';

  @override
  String scenarioClosed(String what) {
    return '«$what» починається в закритому періоді. Змініть або видаліть це у сценарії.';
  }

  @override
  String get scenarioOpenChange => 'Відкрити зміну';

  @override
  String get scenarioClosedFirst => 'Спочатку змініть сценарій.';

  @override
  String get scenarioApplying => 'Застосовуємо';

  @override
  String get scenarioApplied => 'План змінено, сценарій вимкнено';

  @override
  String get scenarioKeep => 'Залишити сценарієм';

  @override
  String get scenarioIsOff => 'Сценарій вимкнено';

  @override
  String get scenarioIsOffText =>
      'Його застосували або вимкнули на іншому пристрої.';

  @override
  String get scenarioWith => 'зі сценарієм';

  @override
  String get scenarioTurnOff => 'Вимкнути';

  @override
  String scenarioTurnOffOf(String name) {
    return 'Вимкнути «$name»';
  }

  @override
  String scenarioChart(
    String name,
    String usual,
    String cautious,
    String date,
  ) {
    return '$name: на $date звичайний $usual, обережний $cautious.';
  }

  @override
  String get scenarioGoals => 'Цілі зі сценарієм';

  @override
  String scenarioSame(String dates) {
    return 'без змін: $dates';
  }
}
