// ignore_for_file: deprecated_member_use

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Vektor';

  @override
  String get startErrorTitle => 'Vektor не запускается';

  @override
  String get startErrorText =>
      'Не удалось открыть данные на этом устройстве. Они не удалены. Попробуйте открыть Vektor ещё раз.';

  @override
  String get startErrorNoStorage =>
      'Этот браузер не даёт Vektor хранить данные. В некоторых браузерах так работает приватное окно. Откройте Vektor в обычном окне или в другом браузере.';

  @override
  String get startErrorSignOut => 'Выйти и удалить данные';

  @override
  String get tryAgain => 'Повторить';

  @override
  String tryAgainOther(String action) {
    return 'Ещё раз отправит «$action».';
  }

  @override
  String get back => 'Назад';

  @override
  String get signInSubtitle => 'Дорога от выплаты до выплаты';

  @override
  String get signInAddress => 'Адрес сервера';

  @override
  String get signInLogin => 'Логин';

  @override
  String get signInPassword => 'Пароль';

  @override
  String get addressMissing => 'Введите адрес сервера.';

  @override
  String get loginMissing => 'Введите логин.';

  @override
  String get signInAction => 'Войти';

  @override
  String get signInRunning => 'Входим';

  @override
  String get signInNoSignUp =>
      'Здесь нет регистрации: учётную запись создаёт администратор сервера.';

  @override
  String get signInWrong => 'Неверный логин или пароль';

  @override
  String signInSuspended(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Вход приостановлен до $timeString';
  }

  @override
  String get signInSuspendedText => 'Было 5 неудачных попыток подряд.';

  @override
  String get signInTemporaryExpired =>
      'Временный пароль истёк, обратитесь к администратору';

  @override
  String get addressInvalid => 'Это не адрес сервера.';

  @override
  String get addressNotHttps => 'Адрес должен начинаться с https://';

  @override
  String get addressNotOnlyServer => 'Нужен только сервер, без пути и логина.';

  @override
  String get passwordEmpty => 'Введите пароль.';

  @override
  String get serverUnavailable => 'Сервер недоступен';

  @override
  String get serverUnavailableText => 'Проверьте адрес и соединение.';

  @override
  String get serverUnavailableShort => 'Проверьте соединение.';

  @override
  String get serverBusy => 'Сервер занят, попробуйте позже';

  @override
  String get serverBusyText => 'Эта попытка не засчитана.';

  @override
  String get connectionNeeded => 'Нужно соединение с сервером';

  @override
  String get requestRefused => 'Сервер отклонил запрос';

  @override
  String get newPasswordForcedTitle => 'Задайте свой пароль';

  @override
  String get newPasswordForcedSubtitle => 'Вы вошли с временным паролем';

  @override
  String get newPasswordTitle => 'Сменить пароль';

  @override
  String get newPasswordTemporary => 'Временный пароль';

  @override
  String get newPasswordCurrent => 'Текущий пароль';

  @override
  String get newPasswordNew => 'Новый пароль';

  @override
  String get newPasswordRepeat => 'Повторите его';

  @override
  String get newPasswordForcedHint =>
      'Не короче 10 символов, не логин и не временный пароль.';

  @override
  String get newPasswordHint =>
      'Не короче 10 символов, не совпадает с логином.';

  @override
  String get newPasswordFirst => 'Сначала смените пароль';

  @override
  String get newPasswordFirstText => 'Всё остальное откроется после этого.';

  @override
  String get newPasswordForcedAction => 'Сохранить и продолжить';

  @override
  String get newPasswordRunning => 'Сохраняем';

  @override
  String newPasswordTooShort(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count символа',
      many: '$count символов',
      few: '$count символа',
      one: '$count символ',
    );
    return 'Слишком короткий: $_temp0, нужно не меньше 10.';
  }

  @override
  String get newPasswordTooLong => 'Слишком длинный: не больше 1000 символов.';

  @override
  String get newPasswordSameAsLogin => 'Пароль не может совпадать с логином.';

  @override
  String get newPasswordSameAsTemporary =>
      'Это временный пароль. Выберите другой.';

  @override
  String get newPasswordNotRepeated => 'Пароли не совпадают.';

  @override
  String get newPasswordWrong => 'Неверный пароль. Пароль не изменён.';

  @override
  String get newPasswordDone => 'Пароль изменён';

  @override
  String newPasswordSuspended(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Недоступно до $timeString';
  }

  @override
  String get newPasswordSuspendedText => 'Было 5 неверных паролей подряд.';

  @override
  String get feed => 'Лента';

  @override
  String get review => 'Разбор';

  @override
  String get plan => 'План';

  @override
  String get savings => 'Копилки';

  @override
  String get more => 'Ещё';

  @override
  String get devices => 'Устройства';

  @override
  String devicesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count устройства',
      many: '$count устройств',
      few: '$count устройства',
      one: '$count устройство',
    );
    return '$_temp0';
  }

  @override
  String get devicesSubtitle => 'Где вы вошли';

  @override
  String get devicesThis => 'это устройство';

  @override
  String get devicesNow => 'сейчас';

  @override
  String get devicesLoading => 'Загружаем данные';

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
  String get devicesEnd => 'Завершить';

  @override
  String get endDeviceTitle => 'Завершить сеанс?';

  @override
  String get endDeviceText =>
      'На этом устройстве придётся войти снова. Его неотправленные записи будут удалены.';

  @override
  String get endDeviceAction => 'Завершить сеанс';

  @override
  String get endDeviceRunning => 'Завершаем сеанс';

  @override
  String get endDeviceKeep => 'Оставить';

  @override
  String get endDevicePartly => 'Завершены не все сеансы этого устройства';

  @override
  String endDevicePartlyText(int ended, int count) {
    return 'Завершено $ended из $count. Устройство ещё может быть в системе.';
  }

  @override
  String get signOut => 'Выйти';

  @override
  String get signOutText => 'данные удалятся с этого устройства';

  @override
  String get signOutTitle => 'Выйти?';

  @override
  String signOutUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Потеряются $count неотправленной записи',
      many: 'Потеряются $count неотправленных записей',
      few: 'Потеряются $count неотправленные записи',
      one: 'Потеряется $count неотправленная запись',
    );
    return '$_temp0';
  }

  @override
  String get signOutUnsentText =>
      'Они ещё не на сервере. Откройте ленту: там видно, что с ними.';

  @override
  String get signOutUnknown => 'Неотправленные записи потеряются';

  @override
  String get signOutUnknownText =>
      'Данные на этом устройстве не открылись, поэтому неизвестно, сколько их.';

  @override
  String get signOutAction => 'Выйти и потерять их';

  @override
  String get signOutStay => 'Остаться в системе';

  @override
  String get signOutRunning => 'Выходим';

  @override
  String get signOutRunningText => 'Это может занять до минуты.';

  @override
  String get wipeErrorTitle => 'Данные ещё на этом устройстве';

  @override
  String get wipeErrorText =>
      'Их не удалось удалить. Повторите. Если не поможет, запустите Vektor ещё раз.';

  @override
  String get deviceAndroid => 'Телефон Android';

  @override
  String get deviceIos => 'iPhone или iPad';

  @override
  String get deviceMac => 'Mac';

  @override
  String get deviceLinux => 'Компьютер с Linux';

  @override
  String get deviceWindows => 'Компьютер с Windows';

  @override
  String deviceWeb(String device) {
    return '$device, веб';
  }

  @override
  String get saving => 'Сохраняем';

  @override
  String get save => 'Сохранить';

  @override
  String get continueAction => 'Продолжить';

  @override
  String get choose => 'Выбрать';

  @override
  String get search => 'Поиск';

  @override
  String get searchNothing => 'Ничего не найдено';

  @override
  String stepOf(int step, int count) {
    return 'Шаг $step из $count';
  }

  @override
  String get setupBasics => 'Начнём с основного';

  @override
  String get language => 'Язык';

  @override
  String get theme => 'Тема';

  @override
  String get themeNote => 'только на этом устройстве';

  @override
  String get themeMode => 'Режим';

  @override
  String get themeSystem => 'Как в системе';

  @override
  String get themeLight => 'Светлый';

  @override
  String get themeDark => 'Тёмный';

  @override
  String get palette => 'Палитра';

  @override
  String get paletteWarmRoad => 'Тёплая дорога';

  @override
  String get paletteSea => 'Море';

  @override
  String get paletteForest => 'Лес';

  @override
  String get paletteGraphite => 'Графит';

  @override
  String get iconFollowsTheme => 'Иконка в цветах темы';

  @override
  String get iconFollowsThemeAndroid =>
      'Иконка меняется, когда вы выходите из приложения или блокируете экран. Приложение при этом закрывается: всё, что вы не сохранили, пропадёт. Ярлык на главном экране может исчезнуть или сдвинуться.';

  @override
  String get iconFollowsThemeWeb => 'Меняется иконка вкладки.';

  @override
  String get mainCurrency => 'Основная валюта';

  @override
  String get mainCurrencyHint =>
      'В ней считаются план и прогноз. Сменить её можно, только пока в приложении ещё ничего нет.';

  @override
  String get mainCurrencyFixed => 'уже есть счёт';

  @override
  String get mainCurrencyRefused =>
      'Основную валюту можно сменить, только пока в приложении ещё ничего нет, поэтому она остаётся прежней.';

  @override
  String get mainCurrencyLocked => 'Её не изменить: уже есть счёт.';

  @override
  String get mainCurrencyMissing => 'Выберите основную валюту.';

  @override
  String get timeZone => 'Часовой пояс';

  @override
  String get timeZoneOfDevice => 'Как на этом устройстве';

  @override
  String get timeZoneNote => 'даты закрытых периодов не меняются';

  @override
  String get timeZoneRefused =>
      'Сервер не знает этот часовой пояс. Выберите другой.';

  @override
  String get timeZoneMissing => 'Выберите часовой пояс.';

  @override
  String get timeZoneSearchHint => 'По-английски, например Europe/Warsaw.';

  @override
  String get setupResumed => 'В прошлый раз вы остановились здесь';

  @override
  String get setupResumedText => 'Всё, что вы ввели, сохранено.';

  @override
  String get setupAccounts => 'Ваши счета';

  @override
  String get setupAccountsText => 'С тем, что на них сейчас.';

  @override
  String get setupThreshold => 'Какая трата для вас крупная?';

  @override
  String get setupThresholdNote => 'Внимания попросят только крупные';

  @override
  String get setupThresholdNoteText =>
      'Всё, что меньше, считается повседневными тратами.';

  @override
  String get setupIncome => 'Когда и сколько?';

  @override
  String get setupIncomeLater => 'Позже';

  @override
  String get threshold => 'Крупная трата от';

  @override
  String get thresholdFrom => 'От этой суммы';

  @override
  String get thresholdMissing => 'Введите сумму больше нуля.';

  @override
  String get amountRefused => 'Сервер не принял эту сумму.';

  @override
  String get settings => 'Настройки';

  @override
  String get accounts => 'Счета';

  @override
  String get accountsNone => 'Пока нет счетов';

  @override
  String accountsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count счёта',
      many: '$count счетов',
      few: '$count счёта',
      one: '$count счёт',
    );
    return '$_temp0';
  }

  @override
  String get addAccount => 'Добавить счёт';

  @override
  String get addAccountLater => 'Добавить позже';

  @override
  String get accountNew => 'Новый счёт';

  @override
  String get accountBalance => 'На нём сейчас';

  @override
  String get accountBalanceMissing =>
      'Введите, сколько на нём сейчас, можно 0.';

  @override
  String get accountName => 'Название';

  @override
  String get accountNameRefused => 'В названии не больше 200 символов.';

  @override
  String get accountNameMissing => 'Введите название.';

  @override
  String get accountType => 'Тип';

  @override
  String get accountEveryday => 'Повседневный';

  @override
  String get accountSavings => 'Накопительный';

  @override
  String get accountsEveryday => 'Повседневные';

  @override
  String get accountsSavings => 'Накопительные';

  @override
  String get accountEverydayNote => 'повседневный';

  @override
  String get accountSavingsNote => 'накопительный';

  @override
  String get accountAdd => 'Добавить счёт';

  @override
  String get accountAdding => 'Добавляем';

  @override
  String get accountUnconfirmed =>
      'Возможно, счёт уже добавлен. Повторите, чтобы узнать: второй раз он не добавится.';

  @override
  String get accountLeaveTitle => 'Закрыть форму?';

  @override
  String get accountLeaveWarning => 'Возможно, счёт уже создан';

  @override
  String get accountLeaveWarningText =>
      'Проверьте список, когда появится связь.';

  @override
  String get accountLeave => 'Закрыть';

  @override
  String get accountLeaveStay => 'Остаться';

  @override
  String deleteAccountNamed(String name) {
    return 'Удалить $name';
  }

  @override
  String get deleteAccountTitle => 'Удалить счёт?';

  @override
  String get deleteAccountText =>
      'Удалить можно только счёт без операций. После него ничего не останется.';

  @override
  String get deleteAction => 'Удалить';

  @override
  String get deleteRunning => 'Удаляем';

  @override
  String get accountHasTransactions => 'На этом счёте есть операции';

  @override
  String get accountHasTransactionsText =>
      'Его нельзя удалить: пропала бы история. В архиве счёт не участвует в расчётах, а история остаётся.';

  @override
  String get feedEmpty => 'Ваша лента';

  @override
  String get feedNoAccounts => 'Добавьте счёт и текущий остаток';

  @override
  String get feedNoAccountsText =>
      'Лента начинается с того, что у вас есть сейчас.';

  @override
  String todayAt(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'сегодня $timeString';
  }

  @override
  String get balanceNotification => 'уведомление';

  @override
  String get balanceStatement => 'выписка';

  @override
  String get balanceManual => 'вручную';

  @override
  String balanceHold(String amount) {
    return 'заблокировано $amount';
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
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return 'обновлён $_temp0 назад';
  }

  @override
  String get feedOffline => 'нет соединения';

  @override
  String feedDataAsOf(String moment) {
    return 'Данные: $moment';
  }

  @override
  String get feedCanSpend => 'Можно потратить';

  @override
  String feedPeriod(String from, String to) {
    return '$from – $to';
  }

  @override
  String feedInitialPeriod(String from) {
    return 'С $from до первой выплаты';
  }

  @override
  String feedBalanceAsOf(String date) {
    return 'По остатку на $date';
  }

  @override
  String feedPerDay(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'осталось $count дня',
      many: 'осталось $count дней',
      few: 'осталось $count дня',
      one: 'остался $count день',
    );
    return 'в день,\n$_temp0';
  }

  @override
  String get feedUntilPayout => 'до выплаты';

  @override
  String feedAmountUntilPayout(String amount) {
    return '$amount до выплаты';
  }

  @override
  String feedUntilPayoutPerDay(String amount) {
    return 'до выплаты, $amount в день';
  }

  @override
  String get feedInAccounts => 'На повседневных счетах';

  @override
  String get feedAfterPayments =>
      'На повседневных счетах минус платежи на месяц вперёд';

  @override
  String get feedMadeOf => 'Из чего складывается';

  @override
  String get feedDelayed => 'Выплата задерживается';

  @override
  String feedDelayedText(String date, String today) {
    return 'Ожидалась $date, сегодня $today';
  }

  @override
  String get feedPayoutToday => 'Выплата ожидается сегодня';

  @override
  String get feedInitialNote => 'План начнётся с первой выплаты';

  @override
  String get feedInitialNoteText => 'До неё ничего откладывать не нужно.';

  @override
  String feedReview(int count) {
    return 'Ждут разбора: $count';
  }

  @override
  String get feedNoIncome => 'Настройте выплаты, чтобы увидеть прогноз';

  @override
  String get feedNoIncomeText =>
      'День выплаты и доход, который вы ждёте: обычный и осторожный.';

  @override
  String get feedNotCounted => 'Не получается посчитать числа';

  @override
  String get feedNotCountedText =>
      'Общая сумма слишком большая: скорее всего, на одном из счетов лишние цифры. Введите верный остаток этого счёта.';

  @override
  String get feedOpenAccounts => 'Открыть счета';

  @override
  String get feedUnreadable => 'Обновите приложение';

  @override
  String get feedUnreadableText =>
      'Лента пришла от более новой версии, эта не может её прочитать.';

  @override
  String get feedAdd => 'Добавить расход или доход';

  @override
  String get feedProvisional => 'Предварительно: ещё не всё отправлено';

  @override
  String get feedUnsent =>
      'Введённое сохранено на этом устройстве, отправится позже';

  @override
  String get feedUnsentText => 'После этого числа посчитаются заново.';

  @override
  String feedSent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Отправлено $count записи',
      many: 'Отправлено $count записей',
      few: 'Отправлены $count записи',
      one: 'Отправлена $count запись',
    );
    return '$_temp0';
  }

  @override
  String feedRefused(String reason) {
    return 'Не отправлено: $reason';
  }

  @override
  String feedRefusedCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Не отправлено: $count записи',
      many: 'Не отправлено: $count записей',
      few: 'Не отправлено: $count записи',
      one: 'Не отправлено: $count запись',
    );
    return '$_temp0';
  }

  @override
  String get feedRefusedShow => 'Показать записи';

  @override
  String get feedRefusedHide => 'Скрыть записи';

  @override
  String get feedRefusedAccount => 'счёт удалён или в архиве';

  @override
  String get feedRefusedAccountText => 'Введите запись заново с другим счётом.';

  @override
  String get feedRefusedFuture => 'это время ещё не наступило';

  @override
  String get feedRefusedFutureText =>
      'Проверьте часы устройства и введите запись заново.';

  @override
  String get feedReviewedElsewhere => 'Уже разобрана на другом устройстве';

  @override
  String get feedReviewedElsewhereText => 'Вводить её заново не нужно.';

  @override
  String get feedRefusedOther => 'сервер не принял запись';

  @override
  String get feedRefusedOtherText => 'Введите запись заново.';

  @override
  String feedRefusedBalance(String amount) {
    return 'Остаток $amount';
  }

  @override
  String get feedDiscard => 'Отбросить';

  @override
  String get feedDiscardTitle => 'Отбросить запись?';

  @override
  String get feedDiscardWarning => 'Она есть только на этом устройстве';

  @override
  String get feedDiscardWarningText =>
      'Вернуть её будет нельзя. Если она нужна, сначала введите её заново.';

  @override
  String get feedDiscardKeep => 'Оставить';

  @override
  String feedDiscardOf(String record) {
    return 'Отбросить запись $record';
  }

  @override
  String get feedEnterBalance => 'Ввести остаток';

  @override
  String feedEnterBalanceOf(String name) {
    return 'Ввести остаток счёта $name';
  }

  @override
  String get entryTitle => 'Новая запись';

  @override
  String get entryTransaction => 'Операция';

  @override
  String get entryExpense => 'Расход';

  @override
  String get entryIncome => 'Доход';

  @override
  String get entryAmount => 'Сумма';

  @override
  String get entryAccount => 'Счёт';

  @override
  String get entryWhen => 'Когда';

  @override
  String entryToday(DateTime time) {
    final intl.DateFormat timeDateFormat = intl.DateFormat.Hm(localeName);
    final String timeString = timeDateFormat.format(time);

    return 'Сегодня, $timeString';
  }

  @override
  String get entryFuture =>
      'Это время ещё не наступило. Для будущего есть план.';

  @override
  String get entryFutureMissing => 'Выберите текущее время или более раннее.';

  @override
  String get entryEarlierMissing => 'Выберите более ранний день.';

  @override
  String get entryKind => 'Что это';

  @override
  String get entryEveryday => 'Повседневное';

  @override
  String get entryReview => 'Разобрать позже';

  @override
  String get entryClosed => 'Период закрыт';

  @override
  String get entryClosedText => 'Изменится только его факт, план не изменится.';

  @override
  String get entryClosedReserve =>
      'План закрытого периода не изменится. Резерв исправится сейчас.';

  @override
  String get entrySaveClosed => 'Сохранить в закрытый период';

  @override
  String get entryOffline => 'Сохранится на этом устройстве, отправится позже';

  @override
  String get entryBalanceInstead => 'Ввести остаток на счёте';

  @override
  String get balanceTitle => 'Ввести остаток';

  @override
  String get balanceNow => 'Сейчас на счёте';

  @override
  String balanceCounted(String amount) {
    return 'По расчёту приложения $amount';
  }

  @override
  String get balanceKind => 'Какой остаток';

  @override
  String get balanceKindAvailable => 'Доступный';

  @override
  String get balanceKindPosted => 'Проведённый';

  @override
  String balanceSmallOut(String amount) {
    return '$amount уйдёт в повседневные расходы';
  }

  @override
  String balanceSmallIn(String amount) {
    return '$amount уменьшит повседневные расходы';
  }

  @override
  String get balanceSmallText => 'Разбирать ничего не нужно.';

  @override
  String get balanceSaveReview => 'Сохранить и разобрать';

  @override
  String get balanceSaveLater => 'Сохранить, разобрать позже';

  @override
  String balanceLargeOut(String amount) {
    return '$amount не учтено';
  }

  @override
  String balanceLargeOutText(String threshold) {
    return 'Это не меньше вашего порога $threshold. После сохранения сумма ждёт в разборе.';
  }

  @override
  String balanceLargeIn(String amount) {
    return '$amount откуда-то пришло';
  }

  @override
  String balanceLargeInText(String threshold) {
    return 'Это не меньше вашего порога $threshold. После сохранения сумма ждёт в разборе как поступление.';
  }

  @override
  String get breakdownUntilPayout => 'До выплаты';

  @override
  String breakdownPerDay(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'осталось $count дня',
      many: 'осталось $count дней',
      few: 'осталось $count дня',
      one: 'остался $count день',
    );
    return '$amount в день, $_temp0';
  }

  @override
  String breakdownPerDayInitial(String amount, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return '$amount в день, до первой выплаты $_temp0';
  }

  @override
  String breakdownDelayed(String date) {
    return 'Выплата задерживается, ожидалась $date';
  }

  @override
  String get breakdownAccounts => 'Повседневные счета';

  @override
  String get breakdownReserve => 'Резерв на непредвиденное';

  @override
  String get breakdownContributions => 'Ещё не отложенные взносы';

  @override
  String get breakdownPayments => 'Неоплаченные платежи';

  @override
  String breakdownPayment(String date) {
    return 'Платёж $date';
  }

  @override
  String get breakdownNotCounted => 'Здесь не учтены';

  @override
  String get breakdownNotCountedText =>
      'Следующая выплата и деньги, которые вам должны.';

  @override
  String get breakdownNotCountedPayout => 'Деньги следующей выплаты.';

  @override
  String get breakdownNotCountedNoIncome => 'Деньги, которые вам должны.';

  @override
  String breakdownNextPeriod(String date) {
    return 'Платежи с $date относятся к следующему периоду';
  }

  @override
  String get breakdownNextPeriodText => 'Здесь они не вычтены.';

  @override
  String get reviewEmpty => 'Разбирать нечего';

  @override
  String get reviewEmptyText => 'Здесь появятся крупные и непонятные операции.';

  @override
  String get reviewNote => 'В остатках они уже есть. Скажите, что это было.';

  @override
  String get reviewOfflineText =>
      'Посмотреть можно сейчас, а решить и отменить — когда появится связь.';

  @override
  String get reviewUnsentText =>
      'Если что-то из этого нужно разобрать, оно появится здесь после отправки.';

  @override
  String get reviewEveryday => 'Отметить повседневной';

  @override
  String get reviewKeepLarge => 'Другое крупное';

  @override
  String get reviewKeepIncome => 'Другой доход';

  @override
  String get reviewBalanceLower => 'Остаток меньше, чем насчитало приложение.';

  @override
  String get reviewBalanceHigher => 'Остаток больше, чем насчитало приложение.';

  @override
  String reviewThreshold(String threshold) {
    return 'Не меньше вашего порога $threshold.';
  }

  @override
  String reviewBelowThreshold(String threshold) {
    return 'Меньше вашего порога $threshold, но ещё ждёт вашего решения.';
  }

  @override
  String get reviewWaits => 'Ждёт разбора';

  @override
  String get reviewWaitsText => 'Скажите в «Разборе», что это было.';

  @override
  String get backToReview => 'Вернуть в разбор';

  @override
  String get reviewExpenseNow =>
      'Сейчас она в повседневных тратах, пока вы не скажете, что это другое.';

  @override
  String get reviewIncomeNow =>
      'Сейчас уменьшает повседневные траты, как возврат. «Другой доход» это отменит.';

  @override
  String get reviewSavingsAccount =>
      'Это накопительный счёт: повседневные траты не изменятся.';

  @override
  String get reviewForgotExpense =>
      'Забыли записать трату после прошлого остатка? Добавьте её на этот счёт со временем оплаты, не «сейчас»: разница уменьшится.';

  @override
  String get reviewForgotIncome =>
      'Забыли записать доход после прошлого остатка? Добавьте его на этот счёт со временем, когда он пришёл, не «сейчас»: разница уменьшится.';

  @override
  String get reviewAgain => 'Снова ждёт разбора.';

  @override
  String reviewDoneEveryday(String amount) {
    return '$amount: теперь повседневная';
  }

  @override
  String reviewDoneLarge(String amount) {
    return '$amount: другое крупное';
  }

  @override
  String reviewDoneIncome(String amount) {
    return '$amount: другой доход';
  }

  @override
  String reviewDoneBefore(String amount) {
    return '$amount: уже разобрана';
  }

  @override
  String get duplicateTitle => 'Похоже, это одна и та же операция';

  @override
  String get duplicateHold => 'Похоже на блокировку и её списание';

  @override
  String get duplicateWhyHold =>
      'Сначала банк заблокировал деньги, потом провёл операцию.';

  @override
  String get duplicateWhyUnknown =>
      'Первая — разница в остатке, которую вы уже разобрали. Вторая может быть тем, чего не хватало.';

  @override
  String get duplicateWhyPhones => 'Её увидели два ваших телефона.';

  @override
  String get duplicateWhyStatements => 'В другой выписке банк описал её иначе.';

  @override
  String get duplicateWhySources => 'Счёт, сумма и день совпадают или близки.';

  @override
  String get duplicateCounted => 'учтена';

  @override
  String get duplicateNotCounted => 'пока не учтена';

  @override
  String get duplicateMerge => 'Объединить';

  @override
  String get duplicateDifferent => 'Это разные';

  @override
  String get duplicateMergeSame =>
      '«Объединить»: это одна операция, она учтена один раз, как сейчас.';

  @override
  String duplicateMergeKeeps(String amount) {
    return '«Объединить»: это одна операция, она учтена один раз. Суммы отличаются: останется $amount.';
  }

  @override
  String duplicateMergeAmount(String amount) {
    return '«Объединить»: это одна операция, она учтена один раз. Суммы отличаются: станет $amount.';
  }

  @override
  String duplicatePurposeStays(String purpose) {
    return 'То, на что она была, останется: $purpose.';
  }

  @override
  String get duplicateDifferentText =>
      '«Это разные»: вторая тоже будет учтена. Отменить это нельзя.';

  @override
  String duplicateMerged(String amount) {
    return '$amount: одна операция';
  }

  @override
  String get duplicateMergedText =>
      'Она учтена один раз. Если это ошибка, разъедините её сейчас здесь или позже на странице операции. Тогда учтены будут обе, каждая с назначением, которое было до объединения, или вторая будет ждать в разборе. Вопроса больше не будет.';

  @override
  String get duplicateSeparate => 'Разъединить';

  @override
  String duplicateKept(String amount) {
    return '$amount: две операции';
  }

  @override
  String duplicateKeptText(String name, String date) {
    return 'Учтены обе. Вторая: $name ($date).';
  }

  @override
  String get duplicateKeptWaits =>
      'Учтены обе. Скажите, что это была за вторая операция.';

  @override
  String duplicateMoved(String amount) {
    return 'Первая, $amount, уже переместила деньги в накоплениях или между счетами, с этой суммой. Откройте её и выберите «Изменить, что это было», потом объедините. Или скажите, что это разные.';
  }

  @override
  String duplicateMovedApart(String amount) {
    return 'Она уже переместила деньги в накоплениях или между счетами, с суммой $amount. Выберите «Изменить, что это было» на её странице, потом разъедините.';
  }

  @override
  String duplicatesWaiting(int count) {
    return 'Похожи на повтор: $count';
  }

  @override
  String get duplicatesWaitingText =>
      'Пока вы не решили, учтена и видна только первая из двух.';

  @override
  String get duplicatesOpen => 'Открыть разбор';

  @override
  String reviewLateExpense(String amount) {
    return 'После того как вы разобрали разницу $amount, добавились траты, которые были до того остатка. Если какую-то из них вы внесли вручную и она уже входит в эти $amount, удалите её. Иначе скажите, откуда пришли деньги.';
  }

  @override
  String reviewLateIncome(String amount) {
    return 'После того как вы разобрали разницу $amount, добавились доходы, которые были до того остатка. Если какой-то из них вы внесли вручную и он уже входит в эти $amount, удалите его. Иначе скажите, на что ушли деньги.';
  }

  @override
  String get staleHold => 'давно не проведено';

  @override
  String staleHoldSince(String date) {
    return 'заблокировано с $date';
  }

  @override
  String get staleHoldText =>
      '«Банк отменил»: деньги снова ваши, отменить это нельзя. «Оставить»: ничего не изменится, и вопроса больше не будет.';

  @override
  String get staleHoldCancel => 'Банк отменил';

  @override
  String get staleHoldKeep => 'Оставить';

  @override
  String staleHoldCancelled(String amount) {
    return '$amount: отменено банком';
  }

  @override
  String staleHoldKept(String amount) {
    return '$amount: блокировка остаётся';
  }

  @override
  String get staleHoldUsed =>
      'От неё зависит что-то ещё: выплата или накопления. Откройте её и сначала измените это или оставьте блокировку.';

  @override
  String get staleHoldClosed =>
      'Ею оплачено что-то в закрытом периоде. Её можно только оставить.';

  @override
  String get duplicateMergeLater =>
      'Разъединить можно и позже, на странице операции.';

  @override
  String get duplicateMergeAnswers =>
      '«Объединить» ответит и на то, что это было: первая станет повседневной, как вы её внесли.';

  @override
  String get duplicateOpenFirst => 'Открыть первую';

  @override
  String get duplicateOpenSecond => 'Открыть вторую';

  @override
  String duplicateSecondWaits(String name, String date) {
    return 'Вторая ждёт вашего ответа в разборе: $name ($date).';
  }

  @override
  String get joinedTitle => 'Из чего она сложилась';

  @override
  String get joinedText =>
      'Она учтена один раз. Если разъединить, учтены будут обе, каждая с назначением, которое было до объединения. Если вернуть его уже нельзя, вторая будет ждать в разборе. Объединить их снова будет нельзя.';

  @override
  String get joinedClosed =>
      'С ней посчитан закрытый период, поэтому разъединить её нельзя.';

  @override
  String joinedSources(String first, String last) {
    return '$first и $last';
  }

  @override
  String reviewLateExpenseOne(String sorted, String amount, String date) {
    return 'После того как вы разобрали разницу $sorted, добавилась трата $amount от $date';
  }

  @override
  String reviewLateIncomeOne(String sorted, String amount, String date) {
    return 'После того как вы разобрали разницу $sorted, добавился доход $amount от $date';
  }

  @override
  String reviewLateExpenseDelete(String amount) {
    return 'Если она уже входит в эти $amount, удалите её. Иначе скажите, откуда пришли деньги.';
  }

  @override
  String reviewLateIncomeDelete(String amount) {
    return 'Если он уже входит в эти $amount, удалите его. Иначе скажите, на что ушли деньги.';
  }

  @override
  String get reviewLateExpenseBank =>
      'Вместе это больше, чем не хватало. Скажите, откуда пришла остальная часть денег.';

  @override
  String get reviewLateIncomeBank =>
      'Вместе это больше, чем оказалось лишним. Скажите, на что ушла остальная часть денег.';

  @override
  String get reviewLateExpenseOpen => 'Открыть трату';

  @override
  String get reviewLateIncomeOpen => 'Открыть доход';

  @override
  String get reviewLateHistoryOpen => 'Открыть историю счёта';

  @override
  String get staleHoldTitle => 'Что стало с этой блокировкой?';

  @override
  String get staleHoldPaid =>
      'Если банк её отменил, платёж, который ею оплачен, снова станет неоплаченным.';

  @override
  String staleHoldDebt(String kind, String name) {
    return 'Если банк её отменил, запись «$kind» ($name) тоже удалится.';
  }

  @override
  String get staleHoldDebtOff =>
      'Если банк её отменил, долг по ней в модуле «Долги» тоже удалится.';

  @override
  String get staleHoldTransfer =>
      'Это одна сторона перевода. Если банк её отменил, уйдёт только она, вторая останется в операциях.';

  @override
  String get paymentAdd => 'Добавить платёж';

  @override
  String get paymentNew => 'Новый платёж';

  @override
  String get paymentKind => 'Обязательный платёж';

  @override
  String get paymentAddIt => 'Добавить платёж';

  @override
  String get paymentNoAccount =>
      'Сначала добавьте счёт: платежи списываются с него.';

  @override
  String get paymentHowOften => 'Как часто';

  @override
  String get paymentEveryPeriod => 'Каждый период';

  @override
  String get paymentEveryPeriods => 'Раз в несколько периодов';

  @override
  String get paymentOnceAYear => 'Раз в год';

  @override
  String get paymentOnDates => 'По датам';

  @override
  String get paymentPeriodIs => 'Период — от выплаты до выплаты.';

  @override
  String get paymentEvery => 'Раз в';

  @override
  String paymentPeriods(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count периода',
      many: '$count периодов',
      few: '$count периода',
      one: '$count период',
    );
    return '$_temp0';
  }

  @override
  String get paymentMonth => 'Месяц';

  @override
  String get paymentMonthMissing => 'Выберите месяц платежа.';

  @override
  String get paymentDay => 'День';

  @override
  String get paymentDayMissing => 'Выберите день платежа.';

  @override
  String get paymentStart => 'Начиная с';

  @override
  String paymentFirst(String date) {
    return '$date — первый платёж.';
  }

  @override
  String paymentMissed(String date) {
    return '$date уже прошло';
  }

  @override
  String get paymentMissedText =>
      'Этот платёж не вычитается из «можно потратить».';

  @override
  String get paymentMissedCount => 'Учесть и его';

  @override
  String get paymentUntil => 'По какой день';

  @override
  String get paymentNoEnd => 'Без даты окончания';

  @override
  String get paymentNoEndSet => 'Убрать дату окончания';

  @override
  String paymentEndEarly(String date) {
    return 'Выберите $date или более поздний день.';
  }

  @override
  String get paymentDateAdd => 'Добавить дату';

  @override
  String paymentDateDelete(String date) {
    return 'Удалить $date';
  }

  @override
  String get paymentDatesMissing => 'Добавьте дату.';

  @override
  String paymentDateEarly(String date) {
    return '$date раньше изменения. Выберите более ранний день в «С какого дня».';
  }

  @override
  String get paymentFromHint => 'Платежи до этого дня останутся прежними.';

  @override
  String paymentEveryPeriodOn(String day) {
    return 'каждый период, $day';
  }

  @override
  String paymentEveryPeriodsOn(int count, String day) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'раз в $count периода',
      many: 'раз в $count периодов',
      few: 'раз в $count периода',
      one: 'раз в $count период',
    );
    return '$_temp0, $day';
  }

  @override
  String paymentOnceAYearOn(String date) {
    return 'раз в год, $date';
  }

  @override
  String paymentDatesOn(String dates) {
    return '$dates';
  }

  @override
  String paymentUntilOn(String date) {
    return 'по $date';
  }

  @override
  String get paymentsNow => 'Платежи этого периода';

  @override
  String get paymentsMonth => 'Платежи на месяц вперёд';

  @override
  String get paymentUnpaid => 'Ещё не оплачен';

  @override
  String get paymentUnpaidAhead => 'Следующий период, ещё не оплачен';

  @override
  String get paymentPaid => 'Оплачен';

  @override
  String get paymentPaidAhead => 'Оплачен заранее';

  @override
  String get paymentSkipped => 'Пропущен в этом периоде';

  @override
  String get paymentOutside => 'Оплачен другими деньгами';

  @override
  String paymentLine(String date, String state) {
    return '$date · $state';
  }

  @override
  String paymentOn(String date) {
    return 'Обязательный платёж, $date';
  }

  @override
  String get paymentWhich => 'Какой операцией он оплачен?';

  @override
  String paymentExpenseOn(String account) {
    return 'Расход, $account';
  }

  @override
  String get paymentLooksRight => 'подходит';

  @override
  String get paymentChoose => 'Выбрать операцию';

  @override
  String get paymentChooseOther => 'Выбрать другую операцию';

  @override
  String get paymentPaidWith => 'Оплачен этой операцией';

  @override
  String get paymentPaidWithout => 'Оплачен, без операции';

  @override
  String get paymentMarkPaid => 'Отметить оплаченным';

  @override
  String get paymentMarkPaidAhead => 'Отметить оплаченным заранее';

  @override
  String get paymentMarkUnpaid => 'Отметить неоплаченным';

  @override
  String get paymentSkip => 'Пропустить в этом периоде';

  @override
  String get paymentBringBack => 'Вернуть';

  @override
  String get paymentNotCounted => 'Не учитывается в этом периоде';

  @override
  String paymentNext(String date) {
    return 'Следующий — $date, план не меняется.';
  }

  @override
  String get paymentPlanSame => 'План не меняется.';

  @override
  String get paymentNextPeriod => 'Он относится к следующему периоду';

  @override
  String get paymentNextPeriodText =>
      'Выплата задерживается. Если отметить его сейчас, в новом периоде он уже будет оплачен.';

  @override
  String get paymentSettled => 'Он не вычитается из «можно потратить»';

  @override
  String get paymentLinked => 'К нему привязана операция.';

  @override
  String get paymentGone => 'Этого платежа больше нет в текущем периоде';

  @override
  String get paymentChanged => 'Платёж изменился';

  @override
  String get paymentChangedText => 'Вернитесь и откройте его снова.';

  @override
  String paymentIsThis(String name) {
    return 'Это платёж «$name»?';
  }

  @override
  String paymentPlanHas(String amount, String date) {
    return 'В плане $date: $amount.';
  }

  @override
  String get paymentYes => 'Да, оплачен';

  @override
  String get paymentOpen => 'Открыть платёж';

  @override
  String paymentConfirmed(String name) {
    return 'Платёж «$name» отмечен оплаченным';
  }

  @override
  String get undo => 'Отменить';

  @override
  String get alreadyReviewed => 'Операция уже разобрана';

  @override
  String get alreadyReviewedText =>
      'У неё другое назначение. Если платёж оплачен, отметьте его без операции.';

  @override
  String planWas(String amount) {
    return 'было $amount';
  }

  @override
  String get planFromHint => 'В закрытых периодах останется прежний план.';

  @override
  String get everydayNotSet => 'не задано';

  @override
  String get everydayWhat => 'еда, транспорт и другие мелочи';

  @override
  String get everydayEach => 'На каждый период';

  @override
  String get everydayEachText =>
      'на каждый период: еда, транспорт и другие мелочи';

  @override
  String get everydayMissing => 'Введите сумму, можно 0.';

  @override
  String everydaySpentSince(String date) {
    return 'Потрачено с $date';
  }

  @override
  String everydayOver(String amount) {
    return 'На $amount больше плана.';
  }

  @override
  String get everydayBack => 'Вернулось больше, чем потрачено.';

  @override
  String everydayUsually(String amount) {
    return 'Обычно вы тратите $amount';
  }

  @override
  String everydayAverage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Среднее за $count закрытого периода.',
      many: 'Среднее за $count закрытых периодов.',
      few: 'Среднее за $count закрытых периода.',
      one: 'Среднее за $count закрытый период.',
    );
    return '$_temp0';
  }

  @override
  String get everydayUse => 'Взять как новую сумму';

  @override
  String get everydayNoData => 'Недостаточно данных';

  @override
  String get everydayNoDataText => 'Нужен хотя бы 1 закрытый период.';

  @override
  String get incomeExpected => 'Ожидаемый доход';

  @override
  String get incomeRate => 'Ставка × часы';

  @override
  String get incomeUsual => 'Обычный доход';

  @override
  String get incomeCautious => 'Осторожный доход';

  @override
  String get incomeCautiousHint => 'Сколько придёт даже в плохой месяц.';

  @override
  String get incomeUsualTitle => 'Обычный';

  @override
  String get incomeCautiousTitle => 'Осторожный';

  @override
  String get incomeRateOne => 'Ставка';

  @override
  String get incomeHours => 'Часы';

  @override
  String get incomeEach => 'Каждая выплата';

  @override
  String get incomeMissing => 'Введите обычный и осторожный доход.';

  @override
  String get incomeRateMissing => 'Введите ставки и часы.';

  @override
  String get incomeCautiousAbove =>
      'Осторожный доход не может быть больше обычного.';

  @override
  String get incomeCautiousAboveMissing => 'Уменьшите осторожный доход.';

  @override
  String get incomeTooLarge => 'Эта сумма слишком большая.';

  @override
  String get incomeTooLargeMissing => 'Введите доход поменьше.';

  @override
  String get payoutsSetUp => 'Настроить выплаты';

  @override
  String get payoutsAreSetUp =>
      'Выплаты уже настроены. Изменить их можно в плане.';

  @override
  String get payoutsNeedAccount => 'Сначала добавьте счёт';

  @override
  String get payoutsNeedAccountText =>
      'Выплаты приходят на один из ваших счетов.';

  @override
  String get payoutDay => 'День выплаты';

  @override
  String payoutDayOf(String day) {
    return '$day число';
  }

  @override
  String dayOfMonth(String day) {
    return '$day число';
  }

  @override
  String get payoutDayMissing => 'Выберите день выплаты.';

  @override
  String get payoutDayShort => 'В коротком месяце — его последний день.';

  @override
  String get payoutAccount => 'Приходит на счёт';

  @override
  String payoutDayStays(String date) {
    return 'Выплата $date остаётся';
  }

  @override
  String payoutDayStaysThen(String date, String next) {
    return 'Выплата $date остаётся, следующая $next';
  }

  @override
  String get payoutDayStaysText =>
      'Новый день действует с выплаты после ближайшей.';

  @override
  String get planChange => 'Изменение плана';

  @override
  String get planChangeSave => 'Сохранить изменение';

  @override
  String get planFrom => 'С какого дня';

  @override
  String get planReason => 'Причина';

  @override
  String get planReasonMissing => 'Напишите причину.';

  @override
  String get planReasonRefused => 'В причине не больше 1000 символов.';

  @override
  String get planUnchanged => 'Пока ничего не изменилось.';

  @override
  String get planClosed => 'Закрытые периоды не переписываются';

  @override
  String get planClosedText => 'Выберите день текущего периода или позже.';

  @override
  String planIncomeOf(String usual, String cautious) {
    return 'обычный $usual, осторожный $cautious';
  }

  @override
  String planLater(String date, String content) {
    return 'с $date: $content';
  }

  @override
  String get planStart => 'Начните с дохода';

  @override
  String get planSchedule => 'график выплат';

  @override
  String get planReserve => 'резерв на непредвиденное';

  @override
  String get planCushion => 'подушка безопасности';

  @override
  String get roadTitle => 'Дорога впереди';

  @override
  String roadText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Свободные деньги после каждой из $count выплат',
      one: 'Свободные деньги после ближайшей выплаты',
    );
    return '$_temp0';
  }

  @override
  String get roadUsual => 'обычный';

  @override
  String get roadCautious => 'осторожный';

  @override
  String roadUsualOf(String amount) {
    return 'обычный $amount';
  }

  @override
  String roadCautiousOf(String amount) {
    return 'осторожный $amount';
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
    return 'График. При обычном доходе на $from — $usualFrom, на $to — $usualTo. При осторожном доходе от $cautiousFrom до $cautiousTo.';
  }

  @override
  String roadShort(String amount, String date) {
    return '$date не хватит $amount, если доход осторожный';
  }

  @override
  String roadShortUsual(String amount, String date) {
    return '$date не хватит $amount даже при обычном доходе';
  }

  @override
  String roadRunsOut(String date) {
    return 'Деньги закончатся $date';
  }

  @override
  String roadIncomeZeroFrom(String date) {
    return 'С $date доход 0.';
  }

  @override
  String roadFirstShort(String date) {
    return 'При осторожном доходе $date будет первая нехватка.';
  }

  @override
  String get roadOverstated =>
      'Прогноз без резерва на непредвиденное, скорее всего завышен';

  @override
  String get roadUnsent => 'В прогнозе нет записей, которые ещё не отправлены.';

  @override
  String get payouts => 'Выплаты';

  @override
  String get payoutsFree => 'Свободно после выплаты';

  @override
  String payoutsShowAll(int count) {
    return 'Показать все $count';
  }

  @override
  String get payoutsShowFewer => 'Показать меньше';

  @override
  String payoutFreeOf(String day) {
    return '$day, свободно после выплаты';
  }

  @override
  String get payoutDelayed => 'задерживается';

  @override
  String payoutShort(String amount) {
    return 'Не хватит $amount';
  }

  @override
  String get payoutIncomeZero => 'Доход 0';

  @override
  String payoutCorridor(String from, String to) {
    return 'от $from до $to';
  }

  @override
  String get payoutPayments => 'Обязательные платежи';

  @override
  String get payoutEveryday => 'Повседневные траты';

  @override
  String get payoutEvents => 'События года';

  @override
  String get payoutLine => 'Для людей и на непредвиденное';

  @override
  String get payoutContributions => 'Взносы в копилки и подушку';

  @override
  String payoutOn(String date) {
    return 'Выплата $date';
  }

  @override
  String payoutUntil(String date) {
    return 'До $date';
  }

  @override
  String payoutShortCautious(String amount) {
    return 'Не хватит $amount, если доход осторожный';
  }

  @override
  String payoutShortUsual(String amount) {
    return 'Не хватит $amount даже при обычном доходе';
  }

  @override
  String get payoutDelayedTitle => 'Задерживается';

  @override
  String payoutDelayedText(String date) {
    return 'Ожидалась $date, ещё не подтверждена.';
  }

  @override
  String get payoutFreeBefore => 'Свободно до выплаты';

  @override
  String get payoutFreeAfter => 'Свободно после';

  @override
  String get payoutCanSpend => 'Можно потратить до неё';

  @override
  String get payoutEverydayLeft => 'Повседневные траты до неё';

  @override
  String get payoutGoesOut => 'Уходит';

  @override
  String get payoutNothingOut =>
      'Платежи и повседневные траты ещё не запланированы.';

  @override
  String get payoutGone => 'Этой выплаты больше нет в прогнозе';

  @override
  String get accountInUse => 'Счёт используется в плане';

  @override
  String accountInUseText(String items) {
    return 'Сначала выберите в разделе «План» другой счёт для: $items.';
  }

  @override
  String get planStartText => 'День выплаты, обычная и осторожная сумма.';

  @override
  String get today => 'Сегодня';

  @override
  String get historyEmpty => 'Операций пока нет';

  @override
  String get historyEmptyText => 'Добавьте первую вручную.';

  @override
  String get historyAdd => 'Добавить операцию';

  @override
  String get historyUnsent => 'Ещё не всё отправлено';

  @override
  String get historyUnsentText =>
      'Введённое без соединения появится здесь после отправки.';

  @override
  String get historyAccountGone => 'Этого счёта больше нет';

  @override
  String get historyAccountGoneText => 'Он удалён.';

  @override
  String get transactionUnknown => 'Не учтено';

  @override
  String get transactionEveryday => 'повседневное';

  @override
  String get transactionOther => 'другое крупное';

  @override
  String get transactionOtherIncome => 'другой доход';

  @override
  String get transactionTransfer => 'перевод между своими счетами';

  @override
  String get reviewKeepTransfer => 'Оставить переводом';

  @override
  String get reviewTransfer =>
      'Это перевод между вашими счетами: он не считается ни тратой, ни доходом.';

  @override
  String reviewDoneTransfer(String amount) {
    return '$amount: перевод между своими счетами';
  }

  @override
  String get transactionPurposeChanged => 'Назначение изменено';

  @override
  String get transactionToReview => 'ждёт разбора';

  @override
  String get transactionHold => 'заблокировано';

  @override
  String get transactionSource => 'Источник';

  @override
  String get transactionHistory => 'История';

  @override
  String get transactionRecorded => 'Записана';

  @override
  String get transactionAmountChanged => 'Сумма исправлена';

  @override
  String get transactionAccountChanged => 'Счёт изменён';

  @override
  String get transactionMomentChanged => 'Время изменено';

  @override
  String get transactionNoAccount => 'счёт, которого уже нет';

  @override
  String transactionBecameSpoken(String was, String became) {
    return 'было $was, стало $became';
  }

  @override
  String get transactionLocked => 'Её нельзя изменить или удалить';

  @override
  String get entryAccountGone => 'Этот счёт удалён или в архиве.';

  @override
  String get entryAccountMissing => 'Выберите другой счёт.';

  @override
  String get historyNotLoaded => 'Операции ещё не загружены';

  @override
  String get historyNotLoadedText => 'Они появятся, как только будет связь.';

  @override
  String get transactionLockedPayout => 'Это выплата: от неё считается план.';

  @override
  String get transactionLockedPayoutClosed =>
      'Это выплата закрытого периода: исправить её уже нельзя.';

  @override
  String get correctLockedHold =>
      'Банк ещё не провёл её, поэтому сумма и дата могут измениться. Если банк её отменил, удалите её.';

  @override
  String get correctLockedHoldSide =>
      'Банк ещё не провёл её или вторую сторону, поэтому сумма и дата могут измениться. Если банк её отменил, удалите её.';

  @override
  String get correctLockedUnknown =>
      'Это разница между остатком и тем, что насчитало приложение: сумму и дату задаёт остаток.';

  @override
  String get payoutLockedTitle => 'Удалить нельзя: это выплата';

  @override
  String get payoutLockedText => 'Сумму можно исправить, операцию — заменить.';

  @override
  String get transactionCovered => 'Чем покрыта';

  @override
  String transactionSavedIn(String name) {
    return 'Отложено в «$name»';
  }

  @override
  String correctBothSides(String account) {
    return 'Сумма и дата меняются у обеих сторон перевода, счёт — только у этой: $account.';
  }

  @override
  String correctDayBothSides(String account) {
    return 'Дата меняется у обеих сторон перевода, счёт — только у этой: $account.';
  }

  @override
  String get correctAccountFixed =>
      'Счёт остаётся: на нём накопления этой операции.';

  @override
  String get correctSplitFixed =>
      'Сумма разложена по нескольким копилкам. Чтобы исправить её, сначала отмените назначение, потом разложите сумму заново.';

  @override
  String get correctCancelled =>
      'Назначение отменено. Исправьте сумму, потом разложите её заново.';

  @override
  String get correctUnknownFixed => 'Дата и счёт остаются: их задаёт остаток.';

  @override
  String get correctPayoutNote =>
      'Выплата получит ту же сумму, от неё считается план. Дата и счёт остаются.';

  @override
  String get correctPayoutClosed =>
      'Период этой выплаты закрыт. Сумма остаётся как есть.';

  @override
  String get correctPayoutClosedNote => 'Период этой выплаты закрыт.';

  @override
  String get correctAllRecords =>
      'Она сложена из нескольких записей, изменятся все. Чтобы исправить одну, сначала разъедините их.';

  @override
  String get correctCheck =>
      'Проверьте, что изменится, и нажмите кнопку ещё раз.';

  @override
  String effectSpent(String name) {
    return '$name: потрачено';
  }

  @override
  String get effectPayout => 'Выплата';

  @override
  String get effectLineLeft => 'Люди и непредвиденное: осталось';

  @override
  String effectUnpaid(String name) {
    return '$name: платёж снова станет неоплаченным.';
  }

  @override
  String effectStaysPaid(String name) {
    return '$name: платёж останется оплаченным, его период закрыт.';
  }

  @override
  String effectEveryday(String amount) {
    return '$amount будет считаться повседневной тратой.';
  }

  @override
  String get deleteHold => 'Она будет считаться отменённой банком.';

  @override
  String get deleteHoldSide =>
      'Удалится только эта сторона, как отменённая банком. Вторая останется и будет ждать в разборе.';

  @override
  String get deletePostedSide =>
      'Удалится только эта сторона. Вторая, которую банк ещё не провёл, останется. Если сумма крупная, она будет ждать в разборе.';

  @override
  String get cancelFirst => 'Сначала отмените назначение.';

  @override
  String get giveBackFirst => 'Сначала верните деньги в накопления.';

  @override
  String get deleteSavedTitle => 'Этот перевод изменил ваши накопления';

  @override
  String get deleteThenOneSide =>
      'Потом удалится только эта сторона, вторая останется.';

  @override
  String get deleteUnknown =>
      'Она станет повседневной, и о ней больше не спросят.';

  @override
  String deleteJoined(int count) {
    return 'Объединённых записей: $count';
  }

  @override
  String get deleteJoinedText =>
      'Если объединили по ошибке, разъедините: останутся все операции, снова объединить их будет нельзя. «Удалить» удалит все записи.';

  @override
  String get deleteIf => 'Если удалить';

  @override
  String get deleteAllText => 'Вернуть записи будет нельзя.';

  @override
  String duplicateSeparateOf(String record) {
    return 'Разъединить: $record';
  }

  @override
  String get assignCancelled => 'Назначение отменено';

  @override
  String get assignCancelTitle => 'Отменить назначение?';

  @override
  String get assignCancelStays =>
      'Операция останется. Она станет повседневной или будет ждать в разборе, если она крупная или решалась там.';

  @override
  String get assignCancelTransfer =>
      'Перевод между вашими счетами останется. Если вы решали о нём в разборе, он снова будет ждать там.';

  @override
  String get assignCancelChanged => 'Теперь это другое';

  @override
  String get assignCancelChangedText =>
      'Её назначение уже изменилось. Посмотрите на странице операции.';

  @override
  String cancelledSaved(String amount, String name) {
    return 'Из «$name» убрано $amount.';
  }

  @override
  String cancelledPayment(String name) {
    return '«$name» снова не оплачен.';
  }

  @override
  String cancelledEvent(String name) {
    return 'Она больше не считается тратой на «$name».';
  }

  @override
  String get cancelledPeople =>
      'Она больше не занимает строку «на людей» и резерв.';

  @override
  String historyTied(String amount) {
    return 'К этому счёту привязано $amount.';
  }

  @override
  String get historyArchived => 'Не участвует в расчётах';

  @override
  String get historyArchivedText => 'Счёт в архиве. История остаётся.';

  @override
  String get transactionWrongExpense =>
      'Расход вместо дохода? Удалите запись и введите заново.';

  @override
  String get transactionWrongIncome =>
      'Доход вместо расхода? Удалите запись и введите заново.';

  @override
  String get transactionGone => 'Этой операции больше нет';

  @override
  String get transactionGoneText => 'Её удалили на другом устройстве.';

  @override
  String get transactionEdit => 'Изменить';

  @override
  String transactionWas(String amount) {
    return 'было $amount';
  }

  @override
  String get transactionUnconfirmed =>
      'Возможно, изменение уже сохранено. Повторите, чтобы узнать.';

  @override
  String get transactionNotSaved => 'Не сохранено';

  @override
  String get transactionNotSavedText =>
      'Операцию или счёт удалили на другом устройстве.';

  @override
  String get transferLocked => 'Её нельзя изменить';

  @override
  String get transferName => 'Перевод';

  @override
  String transferTo(String account) {
    return 'Перевод на счёт «$account»';
  }

  @override
  String transferFrom(String account) {
    return 'Перевод со счёта «$account»';
  }

  @override
  String transferRoute(String from, String to) {
    return 'со счёта «$from» на счёт «$to»';
  }

  @override
  String get transferOtherSide => 'Вторая сторона';

  @override
  String transferJoined(String amount) {
    return 'Склеено в перевод: $amount';
  }

  @override
  String transferJoinedText(String from, String to) {
    return 'Со счёта «$from» на счёт «$to». Вторую сторону приложение нашло само.';
  }

  @override
  String get transferOpen => 'Открыть';

  @override
  String get transferHide => 'Скрыть';

  @override
  String get transferChanged => 'Перевод изменился на другом устройстве';

  @override
  String get transferChangedText =>
      'Проверьте, что удалится, и нажмите кнопку ещё раз.';

  @override
  String get reviewSeparate => 'Это разные операции';

  @override
  String transactionIncludedBoth(
    String first,
    String firstMoment,
    String second,
    String secondMoment,
  ) {
    return 'На $firstMoment указан остаток счёта «$first», на $secondMoment — счёта «$second». Операции до этого времени в них уже учтены и их не меняют.';
  }

  @override
  String savingsUsedSpent(String items) {
    return '$items: деньги уже потрачены. Сначала отмените эту трату: она в истории копилки.';
  }

  @override
  String savingsUsedGone(String items) {
    return '$items: в плане этого больше нет, поэтому изменить эти деньги нельзя. Операция останется как есть.';
  }

  @override
  String savingsUsedOpen(String name) {
    return 'Открыть «$name»';
  }

  @override
  String get savingsUsedFirst => 'Сначала отмените трату этих денег.';

  @override
  String get transferDeleteTitle => 'Удалить перевод?';

  @override
  String get transferDeleteBoth =>
      'Удалятся обе записи, вернуть их будет нельзя.';

  @override
  String get transferDeleteApart =>
      'Если это были две разные операции, добавьте каждую заново с той же суммой и датой: они останутся отдельными.';

  @override
  String get transferDeleteSaved =>
      'Накопленное в цели или подушке, к которой он относился, тоже изменится.';

  @override
  String get savingsUsed => 'Эти накопления уже нельзя изменить';

  @override
  String get transactionDeleteTitle => 'Удалить операцию?';

  @override
  String get transactionDeleted => 'Операция удалена';

  @override
  String get transactionDeleteText => 'Вернуть её будет нельзя.';

  @override
  String get transactionEffect => 'Что изменится';

  @override
  String transactionStays(String account, String amount) {
    return '$account: останется $amount';
  }

  @override
  String transactionIncluded(String account, String moment) {
    return 'На $moment указан остаток счёта «$account». Операции до этого времени в нём уже учтены и его не меняют.';
  }

  @override
  String get planNote => 'Изменения здесь не переписывают закрытые периоды.';

  @override
  String get planSaved => 'План сохранён';

  @override
  String get planUnconfirmed =>
      'Возможно, уже добавлено. Повторите, чтобы узнать: второй раз не добавится.';

  @override
  String get planGone => 'Этого больше нет в плане';

  @override
  String get planGoneText => 'Это или его счёт удалили на другом устройстве.';

  @override
  String get planDelete => 'Удалить из плана';

  @override
  String get planDeleteTitle => 'Удалить из плана?';

  @override
  String get planDeleteHint => 'В закрытых периодах всё останется.';

  @override
  String get planDeleted => 'Удалено из плана';

  @override
  String planDeletedFrom(String date) {
    return 'Удалено из плана с $date';
  }

  @override
  String get planDeletedFromText => 'До этого дня его ещё можно изменить.';

  @override
  String planDeletedMissing(String date) {
    return 'Выберите день до $date в поле «С какого дня».';
  }

  @override
  String planDeletedLater(String date) {
    return 'с $date: удалено из плана';
  }

  @override
  String get planHistory => 'История плана';

  @override
  String planLastChange(String date) {
    return 'Последнее изменение $date';
  }

  @override
  String planChangedFrom(String day, String date) {
    return '$day, действует с $date';
  }

  @override
  String planHistoryAdded(String name) {
    return 'Добавлено: $name';
  }

  @override
  String planHistoryDeleted(String name) {
    return 'Удалено: $name';
  }

  @override
  String planHistoryUndone(String name) {
    return 'Отменено: $name';
  }

  @override
  String planReasonSaid(String reason) {
    return '«$reason»';
  }

  @override
  String get planUndoNote =>
      'Отменить изменение можно, пока не начался следующий период.';

  @override
  String planUndoOf(String name) {
    return 'Отменить: $name';
  }

  @override
  String get planUndoTitle => 'Отменить изменение?';

  @override
  String get planUndoText => 'Изменение и его отмена останутся в истории.';

  @override
  String planUndoAdded(String date) {
    return 'То, что добавлено с $date, отмена уберёт из плана.';
  }

  @override
  String planUndoLater(String date) {
    return 'После отмены это будет в плане с $date';
  }

  @override
  String planUndoReserve(String isPayouts, String account) {
    String _temp0 = intl.Intl.selectLogic(isPayouts, {
      'true': 'счёте выплат',
      'other': 'счёте',
    });
    return 'Резерв останется: он будет на $_temp0 «$account».';
  }

  @override
  String get planUndoIncome => 'Без этого выплаты и прогноз не считаются';

  @override
  String get planUndoIncomeText => 'Задать это заново можно в разделе «План».';

  @override
  String get planUndoDeleted => 'Это снова будет в плане.';

  @override
  String get planUndoRunning => 'Отменяем';

  @override
  String get planUndone => 'Изменение отменено';

  @override
  String get planUndoGone => 'Это изменение уже нельзя отменить';

  @override
  String get planUndoGoneText =>
      'План изменили на другом устройстве, или начался новый период.';

  @override
  String planEffectMore(String amount) {
    return 'С каждой выплаты останется на $amount больше';
  }

  @override
  String planEffectLess(String amount) {
    return 'С каждой выплаты останется на $amount меньше';
  }

  @override
  String planEffectShort(String date, String now, String was) {
    return 'При осторожном доходе $date не хватит $now вместо $was.';
  }

  @override
  String planEffectMoves(String from, String to) {
    return 'Первая нехватка будет $to, а не $from, если доход осторожный.';
  }

  @override
  String get planEffectNone =>
      'Нехватки больше нет даже при осторожном доходе.';

  @override
  String planEffectNew(String amount, String date) {
    return 'При осторожном доходе $date не хватит $amount.';
  }

  @override
  String get lineWhat => 'лекарства, ремонт, помощь близким';

  @override
  String get lineEachText => 'на каждый период, остаток идёт в резерв';

  @override
  String get lineOverstatedText =>
      'Задайте сумму для людей и на непредвиденное.';

  @override
  String get lineSetAmount => 'Задать сумму';

  @override
  String get lineAccount => 'Держать резерв на счёте';

  @override
  String get lineAccountText =>
      'Что останется от этой суммы в конце периода, остаётся там как резерв.';

  @override
  String get lineNoAccount =>
      'Сначала добавьте повседневный счёт: на нём хранится резерв.';

  @override
  String get lineNoDataText =>
      'Нужен хотя бы 1 закрытый период с такими расходами.';

  @override
  String get eventsNone =>
      'Отпуск, страховка, подарки: то, что бывает раз в год.';

  @override
  String get eventAdd => 'Добавить событие';

  @override
  String get eventNew => 'Новое событие';

  @override
  String get eventKind => 'Событие года';

  @override
  String get eventAddIt => 'Добавить событие';

  @override
  String get eventAmount => 'Ожидаемая сумма';

  @override
  String get eventOnDate => 'Дата';

  @override
  String get eventInMonth => 'Месяц';

  @override
  String get eventDate => 'День';

  @override
  String get eventDateMissing => 'Выберите день события.';

  @override
  String get eventMonthMissing => 'Выберите месяц события.';

  @override
  String get eventMonthHint =>
      'Оно попадёт в период, где есть первое число этого месяца.';

  @override
  String get eventThisPeriod =>
      'Вычтется в этом периоде, до следующей выплаты.';

  @override
  String eventFromPayout(String date) {
    return 'Из выплаты $date вычтется эта сумма.';
  }

  @override
  String get eventRepeat => 'Повторять';

  @override
  String get eventEveryYear => 'Каждый год';

  @override
  String get eventOnce => 'Один раз';

  @override
  String eventEachYear(String date) {
    return '$date, каждый год';
  }

  @override
  String eventCountsFrom(String date) {
    return 'С события $date действует это изменение.';
  }

  @override
  String get feedAfterPlan => 'На повседневных счетах минус план и резерв';

  @override
  String breakdownOn(String account) {
    return 'На счёте $account';
  }

  @override
  String breakdownSpentOf(String day, String spent, String planned) {
    return '$day, потрачено $spent из $planned';
  }

  @override
  String breakdownSetAside(String done, String planned) {
    return 'отложено $done из $planned';
  }

  @override
  String breakdownLine(String planned, String spent) {
    return '$planned на период, потрачено $spent';
  }

  @override
  String get reserveIn => 'В резерве';

  @override
  String reserveOn(String account) {
    return 'На счёте $account, не входит в «можно потратить»';
  }

  @override
  String get reserveLine => 'Сумма на каждый период';

  @override
  String get reserveLeft => 'Осталось в этом периоде';

  @override
  String get reserveLineLater => 'Действует со следующей выплаты.';

  @override
  String get reserveExpenses => 'Расходы этого периода';

  @override
  String reserveByLine(String amount) {
    return 'из суммы на период $amount';
  }

  @override
  String reserveByReserve(String amount) {
    return 'из резерва $amount';
  }

  @override
  String reserveUncovered(String amount) {
    return 'не покрыто $amount';
  }

  @override
  String get reserveEmpty => 'Он пополняется сам';

  @override
  String get reserveEmptyText =>
      'Когда период закрывается, сюда переходит неизрасходованная часть суммы для людей и на непредвиденное.';

  @override
  String get reserveChange => 'Сменить счёт';

  @override
  String reserveReplenish(String from, String to) {
    return 'Остаток за $from – $to';
  }

  @override
  String get reserveReplenishOther => 'Остаток закрытого периода';

  @override
  String get reserveConsume => 'Сверх суммы на период';

  @override
  String get reserveCorrection => 'Поправка закрытого периода';

  @override
  String planUndoFrom(String date) {
    return 'Действует с $date';
  }

  @override
  String get savingsNoAccount => 'Копилкам и подушке нужен накопительный счёт';

  @override
  String get savingsNoAccountText =>
      'Деньги на них лежат там, отдельно от повседневных.';

  @override
  String get savingsCreateAccount => 'Создать счёт';

  @override
  String get savingsNoPots => 'Копилок пока нет';

  @override
  String get savingsNoPotsText =>
      'Копите на что-то к дате или как можно раньше. Подушка нужна для того, что нельзя запланировать.';

  @override
  String get savingsAdd => 'Добавить копилку';

  @override
  String get savingsCushionSetUp => 'Настроить подушку безопасности';

  @override
  String get savingsCushion => 'Подушка безопасности';

  @override
  String get savingsTotal => 'Отложено';

  @override
  String savingsTotalOn(String amount, String account) {
    return '$account: $amount';
  }

  @override
  String savingsOf(String size) {
    return 'из $size';
  }

  @override
  String get savingsBuilding => 'копится';

  @override
  String get savingsNotOnTrack => 'не успевает';

  @override
  String get savingsReached => 'накоплено';

  @override
  String get savingsDeadline => 'срок прошёл';

  @override
  String get savingsFull => 'полная';

  @override
  String get savingsRecovering => 'восстанавливается';

  @override
  String savingsThisPeriod(String amount) {
    return '$amount в этом периоде';
  }

  @override
  String get savingsNotYet => 'ещё не отложено';

  @override
  String get savingsDone => 'отложено';

  @override
  String savingsLeft(String amount) {
    return 'осталось отложить $amount';
  }

  @override
  String savingsNeededBy(String date) {
    return 'Нужно к $date';
  }

  @override
  String savingsReachedOn(String dates) {
    return 'Накопится: $dates';
  }

  @override
  String savingsFullOn(String dates) {
    return 'Заполнится: $dates';
  }

  @override
  String savingsDateBoth(String date) {
    return '$date, и при осторожном доходе тоже';
  }

  @override
  String savingsDatesApart(String usual, String cautious) {
    return '$usual, при осторожном доходе $cautious';
  }

  @override
  String get savingsFar => 'не раньше чем через 12 выплат';

  @override
  String get savingsOffline =>
      'Копилки можно менять только при соединении с сервером.';

  @override
  String potByDate(String date) {
    return 'К $date';
  }

  @override
  String get potAsap => 'Как можно раньше';

  @override
  String get potAccumulated => 'Накоплено';

  @override
  String potOnTrack(String date) {
    return 'Успевает к $date';
  }

  @override
  String potNotOnTrack(String date) {
    return 'Не успевает к $date';
  }

  @override
  String potShortfall(String left, String date, String amount) {
    return 'При осторожном доходе от выплаты $date на эту копилку останется $left, а нужно $amount.';
  }

  @override
  String get potNoPayout => 'До этой даты нет ни одной выплаты.';

  @override
  String get potMoveDate => 'Перенести дату';

  @override
  String get potReduce => 'Уменьшить сумму';

  @override
  String get potReached => 'Копилка собрана';

  @override
  String get potReachedText => 'Взносы остановлены. Деньги ждут покупки.';

  @override
  String potDeadline(String amount, String size) {
    return 'Срок прошёл, накоплено $amount из $size';
  }

  @override
  String get potDeadlineText =>
      'Взносы равны 0, пока вы не решите, что дальше.';

  @override
  String get potNewDate => 'Назначить новую дату';

  @override
  String get potGoOn => 'Копить дальше как можно раньше';

  @override
  String get cushionFull => 'Подушка полная';

  @override
  String get cushionFullText => 'Взносы продолжаются, она растёт без предела.';

  @override
  String get potPeriod => 'В этом периоде';

  @override
  String potPeriodState(String amount, String state) {
    return '$amount, $state';
  }

  @override
  String get potStartsLater => 'со следующей выплаты';

  @override
  String get potPayoutsLeft => 'Осталось выплат';

  @override
  String get potReachedOn => 'Накопится';

  @override
  String get cushionFullOn => 'Заполнится';

  @override
  String get potRecord => 'Записать перевод';

  @override
  String get potRecordHint =>
      'Сначала переведите деньги в банке, потом запишите перевод здесь.';

  @override
  String get potEdit => 'Изменить';

  @override
  String get potGone => 'Этой копилки больше нет в плане';

  @override
  String get potHistoryEmpty => 'Пока ничего не отложено.';

  @override
  String potTransferFrom(String account) {
    return 'Перевод со счёта $account';
  }

  @override
  String get potTransfer => 'Перевод';

  @override
  String get potOpeningAmount => 'Начальная сумма';

  @override
  String get potChangeSplit => 'Изменить, куда отложено';

  @override
  String potChangeSplitOf(String date) {
    return 'Изменить, куда отложено, $date';
  }

  @override
  String get potNew => 'Новая копилка';

  @override
  String get potEditTitle => 'Изменить копилку';

  @override
  String get cushionEditTitle => 'Изменить подушку';

  @override
  String get potAmount => 'Сколько нужно';

  @override
  String get potKind => 'Как копить';

  @override
  String get potKindDate => 'К дате';

  @override
  String get potDate => 'Нужно к';

  @override
  String get potDateMissing => 'Выберите дату.';

  @override
  String get potDatePassed => 'Эта дата уже прошла. Выберите дату в будущем.';

  @override
  String get potEach => 'С каждой выплаты';

  @override
  String get potEachMissing => 'Введите, сколько откладывать с каждой выплаты.';

  @override
  String get potOpening => 'Уже отложено';

  @override
  String get potOpeningHint =>
      'Сколько на этом счёте уже лежит для неё. «Можно потратить» от этого не меняется. Исправить можно, удалив и добавив заново, пока её не меняли, не было переводов и не начался новый период.';

  @override
  String get potOpeningRefused => 'На этом счёте нет столько свободных денег.';

  @override
  String get potAddIt => 'Добавить копилку в план';

  @override
  String get cushionWhat => 'На то, чего нельзя запланировать';

  @override
  String get cushionSize => 'Размер';

  @override
  String get cushionSave => 'Сохранить подушку';

  @override
  String cushionHint(String amount) {
    return 'Три периода по вашему плану: $amount';
  }

  @override
  String get cushionHintText =>
      'Обязательные платежи, повседневные траты, люди и непредвиденное.';

  @override
  String get cushionUse => 'Взять как размер';

  @override
  String get cushionEachHint => 'Взносы продолжаются и после заполнения.';

  @override
  String potEffect(String amount) {
    return '$amount с каждой выплаты';
  }

  @override
  String potEffectWas(String amount, String was) {
    return '$amount с каждой выплаты вместо $was';
  }

  @override
  String get potEffectNow =>
      'Первый взнос вычтется из «можно потратить» уже сейчас.';

  @override
  String get potEffectLater => 'Первый взнос будет со следующей выплаты.';

  @override
  String potEffectReached(String date) {
    return 'Накопится: $date';
  }

  @override
  String cushionEffectFull(String date) {
    return 'Заполнится: $date';
  }

  @override
  String get potEffectIf => 'Если денег хватит в каждой выплате.';

  @override
  String get splitTitle => 'Куда отложено?';

  @override
  String splitTo(String account) {
    return 'Перевод на счёт $account';
  }

  @override
  String splitToAlone(String account) {
    return 'На счёт $account';
  }

  @override
  String get splitMoved => 'Переведено в накопления';

  @override
  String get splitAside => 'Отложено';

  @override
  String splitFrom(String account, String date) {
    return 'Со счёта $account, $date';
  }

  @override
  String splitNotYet(String amount) {
    return 'ещё не отложено $amount';
  }

  @override
  String get splitLeft => 'Осталось распределить';

  @override
  String splitMissing(String amount) {
    return 'Распределите ещё $amount.';
  }

  @override
  String splitOver(String amount) {
    return 'Это на $amount больше, чем есть.';
  }

  @override
  String get splitPlain => 'Просто перевод, не в копилки';

  @override
  String get splitSaved => 'Перевод сохранён';

  @override
  String get splitSavedAlone => 'Сохранено';

  @override
  String get splitUnconfirmed =>
      'Возможно, это уже сохранено. Повторите, чтобы узнать: дважды это не сохранится.';

  @override
  String get entryTransfer => 'Перевод';

  @override
  String get entryFrom => 'Со счёта';

  @override
  String get entryTo => 'На счёт';

  @override
  String get entryTransferSave => 'Сохранить перевод';

  @override
  String get entrySameAccount => 'Выберите два разных счёта.';

  @override
  String get entryOneAccount =>
      'Сначала добавьте ещё один счёт: для перевода нужны два.';

  @override
  String get entryTransferNote =>
      'Vektor не переводит деньги: запишите то, что уже перевели в банке.';

  @override
  String get entryTransferOnline => 'Для перевода нужно соединение с сервером.';

  @override
  String feedNotYet(String name) {
    return '$name: ещё не отложено';
  }

  @override
  String feedNotOnTrack(String name) {
    return '$name: не успевает к сроку';
  }

  @override
  String get feedOpenPot => 'Открыть копилку';

  @override
  String feedAboveBalance(String amount) {
    return 'Отложено больше, чем есть на счёте: $amount';
  }

  @override
  String feedAboveBalanceText(String account) {
    return '$account: введите остаток или запишите перевод на этот счёт. Если деньги потрачены из копилки, запишите покупку в этой копилке.';
  }

  @override
  String payoutGoalReached(String name) {
    return '$name: накоплено';
  }

  @override
  String get payoutCushionFull => 'Подушка полная';

  @override
  String payoutAccumulated(String amount) {
    return '$amount после этой выплаты';
  }

  @override
  String get transactionToSavings => 'отложено';

  @override
  String get planUndoHasMoney =>
      'План изменили на другом устройстве, начался новый период, или в ней уже есть деньги.';

  @override
  String get savingsUnnamed => 'Копилка';

  @override
  String get originAsk => 'Откуда деньги?';

  @override
  String get originOwn => 'Перевод со своего счёта';

  @override
  String get originOwnHint => 'Засчитается как взнос этого периода.';

  @override
  String get originOutside => 'Деньги извне';

  @override
  String get originOutsideHint =>
      'Это не заменяет взнос из выплаты: он остаётся, пока цель не набрана.';

  @override
  String get originMissing => 'Укажите, откуда деньги.';

  @override
  String get originRow => 'Откуда деньги';

  @override
  String get originUnsaid => 'не указано';

  @override
  String get originRowOwn => 'свой счёт';

  @override
  String get originRowOutside => 'извне';

  @override
  String get originSay => 'Указать';

  @override
  String get originChange => 'Изменить источник';

  @override
  String reviewDoneSetAside(String amount, String name) {
    return '$amount: отложено, $name';
  }

  @override
  String get transactionOutside => 'деньги извне';

  @override
  String get transactionToSavingsOwn => 'отложено, со своего счёта';

  @override
  String get transactionToSavingsOutside => 'отложено, деньги извне';

  @override
  String get splitOpen => 'Открыть операцию';

  @override
  String planPotBy(String date) {
    return 'к $date';
  }

  @override
  String planPotAsap(String amount) {
    return 'как можно раньше, $amount с каждой выплаты';
  }

  @override
  String get potReachedNew => 'Взносы не нужны.';

  @override
  String get potDelete => 'Удалить копилку';

  @override
  String get cushionDelete => 'Удалить подушку';

  @override
  String get potOpeningFix =>
      'Чтобы исправить начальную сумму, удалите и добавьте заново. Это можно, пока её не меняли, не было переводов и не начался новый период.';

  @override
  String get potLeaveWarning => 'Возможно, уже добавлено';

  @override
  String get transferLeaveWarning => 'Возможно, перевод уже сохранён';

  @override
  String get transferLeaveWarningText =>
      'Проверьте историю счёта, когда появится связь.';

  @override
  String get potDeleteTitle => 'Удалить копилку?';

  @override
  String get cushionDeleteTitle => 'Удалить подушку?';

  @override
  String get potDeleteText => 'Уйдёт из плана. В истории плана это останется.';

  @override
  String potDeleteMoney(String amount) {
    return '$amount останутся на счёте и перестанут быть отложенными.';
  }

  @override
  String get potDeleted => 'Копилка удалена';

  @override
  String get cushionDeleted => 'Подушка удалена';

  @override
  String get potDeleteChanged =>
      'Чтобы удалить, сначала отмените изменения в истории плана.';

  @override
  String get rules => 'Правила переводов';

  @override
  String rulesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count правил',
      few: '$count правила',
      one: '$count правило',
      zero: 'Правил пока нет',
    );
    return '$_temp0';
  }

  @override
  String get rulesNote =>
      'Новый перевод ровно на эту сумму откладывается без вопросов.';

  @override
  String get rulesEmptyText =>
      'Если вы всегда переводите в накопления одну и ту же сумму, правило отложит её без разбора.';

  @override
  String get ruleAdd => 'Добавить правило';

  @override
  String ruleSpoken(String amount, String name) {
    return '$name: $amount';
  }

  @override
  String ruleRoute(String from, String to) {
    return 'Со счёта «$from» на «$to»';
  }

  @override
  String ruleRouteAny(String to) {
    return 'С любого счёта на «$to»';
  }

  @override
  String get ruleNew => 'Новое правило';

  @override
  String get ruleTitle => 'Правило';

  @override
  String get ruleAmount => 'Точная сумма';

  @override
  String get ruleAmountMissing => 'Введите сумму.';

  @override
  String get ruleFrom => 'Со счёта, если хотите';

  @override
  String get ruleAnyAccount => 'Любой счёт';

  @override
  String get ruleFor => 'Куда отложить';

  @override
  String get ruleTargetMissing => 'Выберите, куда отложить.';

  @override
  String get ruleNoPots => 'На этом счёте пока не на что откладывать.';

  @override
  String get ruleOnlyNew =>
      'Правило действует только на новые операции. То, что уже записано, не изменится.';

  @override
  String ruleTaken(String name) {
    return 'С этой суммой и этими счетами уже есть правило: $name.';
  }

  @override
  String get ruleSimilar => 'Есть похожее правило';

  @override
  String ruleSimilarText(String route, String name) {
    return '$route: $name. Если подходят оба, сработает то, где указан счёт, с которого уходят деньги.';
  }

  @override
  String get ruleSaved => 'Правило сохранено';

  @override
  String get ruleLeaveWarning => 'Возможно, правило уже добавлено';

  @override
  String get ruleIdle => 'Это правило не действует';

  @override
  String get ruleIdleTarget =>
      'То, на что оно откладывает, удалено или теперь на другом счёте.';

  @override
  String get ruleIdleAccount => 'Его счёт удалён или в архиве.';

  @override
  String get ruleChange => 'Изменить';

  @override
  String get ruleDelete => 'Удалить правило';

  @override
  String get ruleDeleteTitle => 'Удалить правило?';

  @override
  String get ruleDeleteText =>
      'То, что оно уже отложило, останется. Новые переводы оно откладывать не будет.';

  @override
  String get ruleDeleted => 'Правило удалено';

  @override
  String get ruleGone => 'Правило не сохранить';

  @override
  String get ruleGoneText =>
      'Правило, его счёт или то, на что оно откладывает, удалили на другом устройстве.';

  @override
  String get byRule => 'Отложено по правилу';

  @override
  String get byRuleUndo => 'Отменить назначение';

  @override
  String byRuleUndoOf(String rule) {
    return 'Отменить назначение: $rule';
  }

  @override
  String byRuleUndone(String amount) {
    return '$amount больше не отложено';
  }

  @override
  String get byRuleNowReview => 'Скажите в «Разборе», что это было.';

  @override
  String get byRuleNowTransfer =>
      'Теперь это просто перевод между вашими счетами, ничего не потрачено.';

  @override
  String get byRuleNowSpent => 'Теперь это повседневная трата.';

  @override
  String get byRuleNowCame => 'Теперь это обычное поступление.';

  @override
  String get transferDeleteRule => 'Для этой суммы есть правило перевода';

  @override
  String get transferDeleteRuleText =>
      'Когда будете добавлять заново, оставьте у расхода «Повседневное». Иначе правило снова склеит их в перевод.';

  @override
  String get transferDeleteRuleOpen => 'Открыть правила';

  @override
  String accountInUseRules(String rules) {
    return 'Сначала удалите в разделе «Копилки» правила переводов: $rules.';
  }

  @override
  String accountInUseRule(String amount, String name) {
    return '$amount ($name)';
  }

  @override
  String get priorities => 'Порядок приоритетов';

  @override
  String get prioritiesText => 'Что урезать последним, если выплаты не хватает';

  @override
  String get prioritiesNote => 'Перетащите строку или нажмите стрелку.';

  @override
  String priorityUp(String name) {
    return '$name: выше';
  }

  @override
  String priorityDown(String name) {
    return '$name: ниже';
  }

  @override
  String priorityPlace(String name, int place, int count) {
    return '$name: место $place из $count';
  }

  @override
  String get priorityByDate => 'по дате';

  @override
  String get prioritiesSave => 'Сохранить порядок';

  @override
  String get prioritiesSaved => 'Порядок сохранён';

  @override
  String get prioritiesChanged => 'Порядок изменили на другом устройстве';

  @override
  String get prioritiesTheirs => 'Взять тот порядок';

  @override
  String get prioritiesMine => 'Оставить мой';

  @override
  String get prioritiesChoose => 'Сначала выберите, какой порядок останется.';

  @override
  String get prioritiesRace =>
      'Другое устройство только что сохранило порядок. Он сейчас появится здесь.';

  @override
  String get ruleAmountTaken =>
      'С этой суммой и этими счетами уже есть другое правило.';

  @override
  String get payoutConfirm => 'Подтвердить выплату';

  @override
  String get payoutReceived => 'Пришло';

  @override
  String payoutExpected(String amount) {
    return 'Ожидалось: $amount';
  }

  @override
  String get payoutInflow => 'Какая это операция';

  @override
  String get payoutInflowNone =>
      'Подходящего поступления в записях пока нет. Подтвердить можно и без него. Остаток изменится, только когда будет записано само поступление.';

  @override
  String get payoutInflowNotChosen =>
      'Выберите операцию, если она уже есть в записях. Подтвердить можно и без неё.';

  @override
  String get payoutInflowDiffers =>
      'У этой операции другая сумма. Остаток считается по операции.';

  @override
  String get payoutInflowRemove => 'Это не она';

  @override
  String get payoutArrived => 'Когда пришла';

  @override
  String get payoutArrivedHint => 'С этого дня начнётся новый период.';

  @override
  String get payoutArrivedFuture => 'Этот день ещё не наступил.';

  @override
  String get payoutArrivedMissing => 'Выберите сегодня или более ранний день.';

  @override
  String get payoutNone => 'Выплаты не будет';

  @override
  String get payoutNoneTitle => 'Выплата запишется как 0';

  @override
  String payoutNoneText(String date) {
    return 'Этот период закроется, с $date начнётся новый. Если деньги придут позже, приложение спросит, не эта ли это выплата.';
  }

  @override
  String get payoutNoneContinue => 'Продолжить без выплаты';

  @override
  String get payoutNoneBack => 'Деньги пришли';

  @override
  String payoutDays(String from, String to) {
    return '$from – $to';
  }

  @override
  String get payoutClose => 'Закрыть период';

  @override
  String get payoutCloseNote =>
      'Что останется без ответа, будет «не отмечено» и никуда не перенесётся.';

  @override
  String get payoutMarkOutside => 'Оплачено мимо записей';

  @override
  String get payoutMarkHappened => 'Было, но мимо записей';

  @override
  String get payoutMarkSkipped => 'Пропущено';

  @override
  String get payoutMarkCarried => 'Перенести в новый период';

  @override
  String get payoutTransferDone => 'Перевод был: записать';

  @override
  String payoutTransferHint(String date) {
    return 'Дата перевода — накануне $date';
  }

  @override
  String get payoutCatchUp => 'Следующие взносы догонят это сами.';

  @override
  String get payoutNotSet => 'Не отложено';

  @override
  String payoutNotSetBy(String date) {
    return 'Не отложено, к $date';
  }

  @override
  String payoutToReserve(String amount) {
    return '$amount уйдёт в резерв';
  }

  @override
  String get payoutToReserveText =>
      'Неистраченная часть «на людей и непредвиденное».';

  @override
  String get payoutAllMarked => 'Всё отмечено';

  @override
  String get payoutAllMarkedText => 'По этому периоду решать нечего.';

  @override
  String get payoutListChanged => 'Список изменился';

  @override
  String get payoutListChangedText =>
      'Что-то уже отметили, выплата ещё не подтверждена. Остальные ответы сохранены: проверьте их и продолжите.';

  @override
  String get payoutShareOut => 'Распределить выплату';

  @override
  String payoutPeriodFrom(String date) {
    return 'Период с $date';
  }

  @override
  String get payoutYouReceived => 'Вы получили';

  @override
  String get payoutFits => 'Всего хватает';

  @override
  String get payoutFitsText => 'Выплата покрывает весь план периода.';

  @override
  String payoutPlanNeeds(String amount) {
    return 'По плану нужно $amount.';
  }

  @override
  String get payoutCutText =>
      'Часть сумм можно уменьшить на этот раз, с конца ваших приоритетов. Сам план не изменится.';

  @override
  String get payoutNoCutText =>
      'Урезать здесь нечего. Платежи приложение не урезает: поменять их суммы можно в «Обязательные платежи».';

  @override
  String payoutStillShort(String amount) {
    return 'Даже с ними не хватит ещё $amount. Платежи приложение не урезает: поменять их суммы можно в «Обязательные платежи».';
  }

  @override
  String payoutOffered(String amount) {
    return 'можно $amount';
  }

  @override
  String payoutLeft(String amount) {
    return '$amount не распределено';
  }

  @override
  String get payoutLeftText =>
      'Это входит в «можно тратить». Можно и отложить, только в этом периоде.';

  @override
  String get payoutPart => 'Отложить только часть';

  @override
  String get payoutWhole => 'Отложить всё';

  @override
  String get payoutPartAmount => 'Сколько отложить';

  @override
  String payoutPartHint(String amount) {
    return 'Не больше $amount.';
  }

  @override
  String get payoutPartMissing => 'Введите, сколько отложить.';

  @override
  String payoutAddConfirm(String amount, String name) {
    return 'Добавить $amount в «$name» и подтвердить';
  }

  @override
  String get payoutLeaveConfirm => 'Оставить на траты и подтвердить';

  @override
  String get payoutCutConfirm => 'Урезать и подтвердить';

  @override
  String get payoutNoCuts => 'Подтвердить без урезаний';

  @override
  String get payoutEditHint =>
      'Нажмите на сумму, чтобы изменить её только на этот период.';

  @override
  String get payoutItemOnly => 'Только на этот период, план не изменится';

  @override
  String get payoutItemUse => 'Взять эту сумму';

  @override
  String get payoutItemMissing => 'Введите сумму, можно 0.';

  @override
  String payoutItemPlanned(String amount) {
    return 'Как в плане: $amount';
  }

  @override
  String payoutItemPlannedHint(String amount) {
    return 'В плане $amount';
  }

  @override
  String get payoutNoForecast => 'Новый план посчитается после подтверждения';

  @override
  String get payoutNoForecastText =>
      'Без ожидаемого дохода приложение не может заранее сравнить выплату с планом.';

  @override
  String get payoutConfirmed => 'Выплата подтверждена';

  @override
  String payoutUnconfirmed(String action) {
    return 'Возможно, она уже подтверждена. «Повторить» отправит то же самое, «$action», и дважды она не подтвердится.';
  }

  @override
  String get payoutLeaveWarning => 'Возможно, выплата уже подтверждена';

  @override
  String get payoutLeaveWarningText => 'Посмотрите в ленте, когда будет связь.';

  @override
  String get payoutAnswersLost => 'Ответы не сохранятся';

  @override
  String get payoutAnswersLostText =>
      'Выплата ещё не подтверждена. Начать заново можно из ленты.';

  @override
  String get payoutElsewhere =>
      'Эту выплату уже подтвердили на другом устройстве';

  @override
  String get payoutNoneElsewhere =>
      'На другом устройстве отметили, что выплаты не было';

  @override
  String payoutElsewhereNone(String date) {
    return 'Выплата 0, с $date идёт новый период.';
  }

  @override
  String payoutElsewhereAmount(String amount, String date) {
    return 'Там $amount, с $date идёт новый период.';
  }

  @override
  String get payoutElsewhereText =>
      'То, что вы выбрали здесь, не сохранено. Сумму можно исправить на странице выплаты.';

  @override
  String get payoutOpen => 'Открыть выплату';

  @override
  String get payoutOffline =>
      'Заполнить можно уже сейчас. Чтобы подтвердить, нужна связь.';

  @override
  String get payoutRefused => 'Эта выплата тем временем изменилась';

  @override
  String get payoutRefusedText =>
      'Ничего не подтверждено. Вернитесь и проверьте сумму и день или откройте выплату из ленты заново.';

  @override
  String get payoutMoved => 'Эта выплата больше не ждёт подтверждения';

  @override
  String get payoutMovedText =>
      'День выплаты изменили. Следующая выплата есть в ленте.';

  @override
  String get payoutInflowUsed => 'Эта операция не может быть выплатой';

  @override
  String get payoutInflowUsedText =>
      'Её тем временем изменили или отнесли к другому. Выберите другую или продолжите без неё.';

  @override
  String get payoutSurplusChanged => 'Свободной суммы стало меньше';

  @override
  String get payoutSurplusChangedText =>
      'Ничего не подтверждено. Отложите меньше или оставьте на траты.';

  @override
  String get payoutWaits => 'Выплата ждёт подтверждения';

  @override
  String get payoutIsThis => 'Это выплата?';

  @override
  String get payoutWaitsToday => 'Сегодня день выплаты.';

  @override
  String payoutWaitsSince(String date) {
    return 'День выплаты $date уже прошёл.';
  }

  @override
  String payoutWaitsOn(String date) {
    return 'День выплаты $date ещё впереди.';
  }

  @override
  String get payoutWaitsText => 'Подтвердите, когда деньги придут.';

  @override
  String get payoutThis => 'Выплата этого периода';

  @override
  String get payoutThisNone => 'В этом периоде выплаты ещё не было';

  @override
  String get payoutThisNoneText =>
      'Она появится здесь, когда вы её подтвердите.';

  @override
  String get payoutWasNone => 'Выплаты не было';

  @override
  String get payoutCorrections => 'Что исправлено';

  @override
  String get payoutCorrect => 'Исправить сумму';

  @override
  String get payoutReplace => 'Заменить операцию';

  @override
  String get payoutLink => 'Привязать операцию';

  @override
  String get payoutLinkAction => 'Привязать эту операцию';

  @override
  String get payoutNoInflow =>
      'Операция не привязана. Остаток изменится, только когда будет записано поступление.';

  @override
  String get payoutInflowMissing => 'На этом устройстве операции ещё нет.';

  @override
  String get payoutCutAccept => 'Урезать';

  @override
  String payoutAdd(String amount, String name) {
    return 'Добавить $amount в «$name»';
  }

  @override
  String get payoutCutSaved => 'Урезания сохранены, только на этот период';

  @override
  String payoutAdded(String amount, String name) {
    return 'Переведите $amount в «$name»';
  }

  @override
  String get payoutCutsUndone => 'Урезания сняты';

  @override
  String get payoutChangeLeave => 'Возможно, изменение уже сохранено';

  @override
  String get payoutSameMissing => 'Введите другую сумму.';

  @override
  String payoutWas(String amount) {
    return 'Было $amount';
  }

  @override
  String payoutAfterShort(String amount) {
    return 'После этого не хватит $amount';
  }

  @override
  String payoutAfterLeft(String amount) {
    return 'После этого $amount не распределено';
  }

  @override
  String get payoutAfterText =>
      'Распределение само не изменится: решите на странице выплаты.';

  @override
  String get payoutCorrectNote =>
      'Меняется только сумма выплаты, от неё считается план. Операция и остаток на счёте останутся как есть.';

  @override
  String get payoutCutsBack =>
      'Если вы урезали суммы, потому что выплаты не было, они вернутся. То, что вы меняли позже, останется.';

  @override
  String get payoutCorrected => 'Выплата исправлена';

  @override
  String get payoutReplaced => 'Операция привязана';

  @override
  String get payoutNoOther => 'Других поступлений нет';

  @override
  String get payoutNoOtherText =>
      'Сначала запишите поступление, потом выберите его здесь.';

  @override
  String get payoutChooseMissing => 'Выберите операцию.';

  @override
  String get payoutLinked => 'привязана сейчас';

  @override
  String get payoutAmountDiffers => 'Сумма другая';

  @override
  String payoutAmountDiffersText(String became, String was) {
    return 'Выплата станет $became вместо $was. Напишите почему.';
  }

  @override
  String get payoutDelayedAsk => 'Это задержанная выплата?';

  @override
  String get payoutDelayedAnswer => 'Ответить';

  @override
  String get payoutDelayedYes => 'Да, это та выплата';

  @override
  String payoutDelayedYesText(String amount) {
    return 'Выплата этого периода станет $amount вместо 0.';
  }

  @override
  String get payoutDelayedNo => 'Нет, другое поступление';

  @override
  String get payoutDelayedNoText =>
      'Выплата останется 0. Деньги войдут в «можно тратить».';

  @override
  String get payoutDelayedOther => 'Теперь это другое поступление';

  @override
  String get closedPeriods => 'Закрытые периоды';

  @override
  String get closedPeriodsText => 'Что ожидалось и что пришло';

  @override
  String get closedNone => 'Закрытых периодов пока нет';

  @override
  String get closedNoneText =>
      'Период закрывается, когда вы подтверждаете следующую выплату.';

  @override
  String get closedInitial => 'Начальный период, прогноза нет';

  @override
  String get closedNoForecast => 'Первая выплата, прогноза нет';

  @override
  String closedForecast(String amount) {
    return 'Прогноз: $amount';
  }

  @override
  String closedUntil(String date) {
    return 'Закрытый период, по $date';
  }

  @override
  String get closedHow => 'Как прошло';

  @override
  String get closedPaid => 'оплачено';

  @override
  String get closedOutside => 'оплачено мимо записей';

  @override
  String get closedHappened => 'было мимо записей';

  @override
  String get closedSkipped => 'пропущено';

  @override
  String get closedCarried => 'перенесено в следующий период';

  @override
  String get closedNotMarked => 'не отмечено';

  @override
  String closedSpent(String amount) {
    return 'потрачено $amount';
  }

  @override
  String get closedSet => 'отложено';

  @override
  String closedSetPart(String amount) {
    return 'отложено $amount';
  }

  @override
  String get closedNotSet => 'не отложено';

  @override
  String closedOf(String spent, String planned) {
    return '$spent из $planned';
  }

  @override
  String get closedToReserve => 'Ушло в резерв';

  @override
  String get closedFromReserve => 'Взято из резерва';

  @override
  String get closedSpentNote => 'Траты посчитаны по записанным операциям.';

  @override
  String get closedFinal => 'Закрытый период исправить уже нельзя.';

  @override
  String get closedNote => 'Поздние изменения плана эту страницу не меняют.';

  @override
  String get scopeWhat => 'Что изменить?';

  @override
  String get inPlan => 'В плане';

  @override
  String scopeOnly(String date) {
    return 'Только $date';
  }

  @override
  String get scopeShow => 'Посмотреть';

  @override
  String eventMovedNow(String date) {
    return 'В этот раз перенесено на $date';
  }

  @override
  String get eventSkippedNow => 'В этот раз пропущено';

  @override
  String oneOffBackToPlan(String amount) {
    return 'Вернуть как в плане: $amount';
  }

  @override
  String get potSkipped => 'пропущено';

  @override
  String get breakdownNotSubtracted => 'В этом периоде не вычитается';

  @override
  String get oneOffPeriodOnly => 'Только этот период';

  @override
  String get oneOffTimeOnly => 'Только в этот раз';

  @override
  String oneOffFor(String from, String to) {
    return 'Только на $from – $to';
  }

  @override
  String get oneOffUntilPayout => 'Только пока не придёт следующая выплата';

  @override
  String get oneOffPeriod => 'В этом периоде';

  @override
  String get oneOffTime => 'В этот раз';

  @override
  String get oneOffMove => 'Перенести';

  @override
  String get oneOffSkip => 'Пропустить';

  @override
  String get oneOffAmount => 'Другая сумма';

  @override
  String get oneOffNewDay => 'Новый день';

  @override
  String get oneOffReason => 'Причина, если хотите';

  @override
  String get oneOffMoveEvent => 'Перенести событие';

  @override
  String get oneOffSkipPot => 'Пропустить взнос';

  @override
  String get oneOffSkipThis => 'Пропустить в этот раз';

  @override
  String oneOffMovesTo(String date) {
    return 'Перейдёт в период с $date';
  }

  @override
  String get oneOffMovesLater => 'Перейдёт в более поздний период';

  @override
  String get oneOffStays => 'Останется в этом периоде';

  @override
  String get oneOffYears => 'План на следующие годы не изменится.';

  @override
  String get oneOffPlan => 'План не изменится';

  @override
  String get oneOffNothing => 'В этом периоде на это ничего не заложено';

  @override
  String oneOffAgainFrom(String date, String amount) {
    return 'С $date снова как в плане: $amount.';
  }

  @override
  String oneOffAgain(String amount) {
    return 'После следующей выплаты снова как в плане: $amount.';
  }

  @override
  String get oneOffNextPayments => 'Следующие платежи останутся как в плане.';

  @override
  String get oneOffNextContributions =>
      'Следующие взносы останутся как в плане.';

  @override
  String get oneOffGoalLater => 'Цель может быть достигнута позже.';

  @override
  String get oneOffCatchUp =>
      'Следующие взносы станут больше, чтобы успеть к сроку.';

  @override
  String get oneOffLighter => 'Следующие взносы станут меньше.';

  @override
  String oneOffDeposited(String amount) {
    return 'Уже отложено $amount, это останется.';
  }

  @override
  String oneOffTooMuch(String amount) {
    return 'На $amount больше, чем осталось от выплаты';
  }

  @override
  String get oneOffTooMuchText => 'Тогда на траты останется меньше.';

  @override
  String get oneOffNowSkipped => 'В этом периоде пропущено';

  @override
  String oneOffNowAmount(String amount, String planned) {
    return 'Сейчас $amount, в плане $planned';
  }

  @override
  String oneOffMoved(String from, String to) {
    return 'Перенесено с $from на $to';
  }

  @override
  String oneOffBackTo(String date) {
    return 'Вернуть на $date';
  }

  @override
  String get oneOffSaved => 'Сохранено, только на этот период';

  @override
  String get oneOffGone => 'Сейчас это нельзя изменить в этом периоде';

  @override
  String get oneOffGoneText =>
      'Это уже оплачено или пропущено, или начался новый период. Вернитесь и посмотрите ещё раз.';

  @override
  String get oneOffRowSkipped => 'в этом периоде пропущено';

  @override
  String oneOffRowAmount(String amount) {
    return 'в этом периоде $amount';
  }

  @override
  String oneOffRowMoved(String date) {
    return 'перенесено на $date';
  }

  @override
  String ruleAnyHint(String to) {
    return 'Срабатывает, когда деньги видны на счёте «$to». Выбирайте счёт, только если «$to» не присылает уведомлений.';
  }

  @override
  String ruleFromAll(String from) {
    return 'Любое списание ровно на эту сумму со счёта «$from» будет отложено, даже если это покупка';
  }

  @override
  String ruleFromWhen(String from, String to) {
    return 'Срабатывает, как только деньги ушли со счёта «$from». Выбирайте его, только если «$to» не присылает уведомлений.';
  }

  @override
  String rulesIdle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count не действуют',
      one: '$count не действует',
    );
    return '$_temp0';
  }

  @override
  String byRuleFrom(String moment, String account) {
    return '$moment, со счёта «$account»';
  }

  @override
  String byRuleTo(String moment, String account) {
    return '$moment, на счёт «$account»';
  }

  @override
  String get prioritiesCalm => 'Пока денег хватает, порядок ничего не меняет';

  @override
  String get prioritiesCut =>
      'Если выплаты не хватит, мы предложим урезать суммы с конца списка, например взносы в копилки. Обязательные платежи не урезаются.';

  @override
  String prioritiesThere(String order) {
    return 'Там: $order';
  }

  @override
  String get spendTitle => 'Откуда взяты деньги?';

  @override
  String spendAccumulated(String amount) {
    return 'накоплено $amount';
  }

  @override
  String get spendTargetMissing => 'Выберите, откуда деньги.';

  @override
  String get spendReasonMissing =>
      'Напишите, зачем вы берёте деньги из подушки.';

  @override
  String spendWithdraw(String amount) {
    return 'Снять $amount';
  }

  @override
  String get spendStatus => 'Статус';

  @override
  String get spendFullLater =>
      'После сохранения вы увидите, когда она снова будет полной.';

  @override
  String spendAbove(String amount) {
    return 'Копилка станет 0, $amount станет крупной тратой';
  }

  @override
  String spendAboveCushion(String amount) {
    return 'Подушка станет 0, $amount станет крупной тратой';
  }

  @override
  String spendLate(String date, String taken, String amount) {
    return 'На $date оттуда можно взять только $taken, $amount станет крупной тратой';
  }

  @override
  String get spendLeaveWarning => 'Возможно, трата уже сохранена';

  @override
  String get spendSaved => 'Трата сохранена';

  @override
  String get withdrawalCancel => 'Отменить снятие';

  @override
  String get withdrawalCancelTitle => 'Отменить снятие?';

  @override
  String get withdrawalCancelText =>
      'Операция вернётся в разбор. Отмена останется в истории.';

  @override
  String get withdrawalCancelled => 'Снятие отменено';

  @override
  String get withdrawalLeave => 'Оставить как есть';

  @override
  String get spendUndo => 'Вернуть деньги в копилку';

  @override
  String get spendUndoTitle => 'Вернуть деньги в копилку?';

  @override
  String get spendUndone => 'Деньги снова в копилке';

  @override
  String potSpent(String amount) {
    return 'Потрачено по назначению, $amount';
  }

  @override
  String get potSpentText => 'Взносы на ту же цель продолжаются.';

  @override
  String get potSpentEvent => 'Потрачено по назначению';

  @override
  String get potWithdrawal => 'Снятие';

  @override
  String get potBack => 'Деньги вернулись';

  @override
  String potRecovery(String date) {
    return 'Снова полная: $date, по расчёту на тот день';
  }

  @override
  String potRest(String amount) {
    return 'Ещё $amount стало крупной тратой';
  }

  @override
  String get potPurchase => 'Записать покупку';

  @override
  String get potTakeOut => 'Снять деньги';

  @override
  String get transactionFromPot => 'из копилки';

  @override
  String get transactionFromCushion => 'из подушки';

  @override
  String get spentFrom => 'Откуда';

  @override
  String get spentTaken => 'Взято оттуда';

  @override
  String get spentRest => 'Крупная трата';

  @override
  String get spentReason => 'Причина';

  @override
  String get spentFull => 'Снова полная, по расчёту тогда';

  @override
  String get spentChange => 'Изменить, откуда деньги';

  @override
  String get reviewSavedFor =>
      'Копили на это? Нажмите «Другое крупное», затем возьмите деньги из копилки.';

  @override
  String get reviewTakeSaved => 'Взять из накоплений';

  @override
  String reviewDoneSaved(String amount, String name) {
    return '$amount: из накоплений, $name';
  }

  @override
  String get entryFromPot => 'Из копилки или подушки';

  @override
  String get entryNotFromPot => 'Просто перевод, не из копилки';

  @override
  String get entryPaidElsewhere => 'Платили с другого счёта?';

  @override
  String entryPaidElsewhereText(String account) {
    return 'Выберите «Перевод»: деньги уйдут со счёта «$account» на тот, с которого вы платили.';
  }

  @override
  String spendTransferNote(String account) {
    return 'После этого можно будет записать саму покупку со счёта «$account».';
  }

  @override
  String get paidWithTitle => 'С какого счёта вы платили?';

  @override
  String paidWithSavings(String account) {
    return 'Со счёта накоплений «$account»';
  }

  @override
  String get paidWithSavingsNote => 'Деньги ушли прямо с него.';

  @override
  String paidWithOther(String account) {
    return 'С другого, например «$account»';
  }

  @override
  String paidWithOtherNote(String account) {
    return 'Сначала переведите на него деньги с «$account» в банке.';
  }

  @override
  String get spendMoveFirst => 'Сначала переведите деньги в банке';

  @override
  String get spendMoveFirstText =>
      'Vektor их не переводит. Когда деньги будут на счёте, с которого вы платили, запишите перевод здесь.';

  @override
  String purchaseNextText(String account) {
    return 'Теперь запишите саму покупку со счёта «$account».';
  }

  @override
  String get purchaseSkip => 'Пропустить, она уже записана';

  @override
  String get entryLarge => 'Крупное';

  @override
  String spendSavedFull(String date) {
    return 'Трата сохранена. Подушка снова будет полной: $date';
  }

  @override
  String get spentClosed => 'Этой копилки больше нет в плане';

  @override
  String get potClose => 'Убрать копилку в архив';

  @override
  String get potCloseTitle => 'Убрать копилку в архив?';

  @override
  String get potCloseText =>
      'Взносы прекратятся и больше не будут вычитаться из «можно потратить».';

  @override
  String get potCloseHistory =>
      'Операции останутся в истории счёта. Пока копилка в архиве, их нельзя отменить, изменить или удалить. После восстановления перевод в неё можно отменить, только когда в ней хватает денег.';

  @override
  String get potCloseRules =>
      'Правила перевода в неё не действуют, пока она в архиве.';

  @override
  String get potCloseLater =>
      'Позже её можно восстановить: архив есть в разделе «Копилки».';

  @override
  String get potCloseKeep => 'Копить дальше';

  @override
  String get potClosed => 'Копилка в архиве';

  @override
  String potCloseSpent(String name) {
    return '«$name» теперь пустая.';
  }

  @override
  String get potSpentEmptyText =>
      'Взносы на ту же цель продолжаются. Если она больше не нужна, уберите копилку в архив.';

  @override
  String withdrawalTransferStays(String account) {
    return 'Перевод на счёт «$account» останется';
  }

  @override
  String get withdrawalTransferStaysText =>
      'Деньги остаются там. Если переведёте их обратно в банке, запишите и этот перевод.';

  @override
  String get purchaseNotSaved => 'Перевод сохранён, покупка не записана';

  @override
  String get purchaseLeave => 'Покупка не записана';

  @override
  String purchaseLeaveText(String account, String amount) {
    return 'Сохранён только перевод: на счёте «$account» на $amount больше, чем в банке.';
  }

  @override
  String get purchaseSkipNote => 'Тогда выберите «Другое крупное» в «Разборе».';

  @override
  String cushionFullAgain(String date) {
    return 'Подушка снова будет полной: $date';
  }

  @override
  String get spentClosedText =>
      'Вернуть в неё деньги нельзя, поэтому операцию нельзя изменить или удалить. Если копилка в архиве, сначала восстановите её в разделе «Копилки».';

  @override
  String get potCloseGone => 'Эта копилка уже в архиве или удалена';

  @override
  String get templates => 'Шаблоны';

  @override
  String get templatesText => 'Как читать уведомления вашего банка';

  @override
  String get templatesSame => 'Одни и те же на всех ваших устройствах';

  @override
  String get templatesNone => 'Шаблонов пока нет';

  @override
  String get templatesNoneText =>
      'Шаблон говорит приложению, где в уведомлениях вашего банка сумма, магазин и остаток. Вставьте одно из них, и Vektor сделает по нему шаблон.';

  @override
  String get templatesOffline =>
      'Шаблоны можно менять только при соединении с сервером.';

  @override
  String get templateNoAccount => 'Счёт выбирается в «Уведомлениях банков»';

  @override
  String get templateNew => 'Новый шаблон';

  @override
  String get templateImport => 'Загрузить из файла';

  @override
  String get sampleTitle => 'Вставьте уведомление';

  @override
  String get sampleText =>
      'Скопируйте текст уведомления о покупке и вставьте сюда. Vektor покажет, что он понял, до того как что-то сохранить.';

  @override
  String get sampleAnother => 'Другой пример';

  @override
  String get sampleAnotherText =>
      'Вставьте снятие наличных, поступление или возврат: один шаблон читает все уведомления банка.';

  @override
  String get sampleField => 'Текст уведомления';

  @override
  String get samplePrivate => 'Текст остаётся на этом устройстве';

  @override
  String get samplePrivateText =>
      'Он не уходит ни на сервер, ни в файл. Сохраняются только правила, сделанные по нему.';

  @override
  String get sampleUse => 'Взять этот текст';

  @override
  String get sampleReading => 'Читаю';

  @override
  String get sampleMissing => 'Вставьте текст.';

  @override
  String get sampleTooLong =>
      'Это длиннее уведомления. Вставьте только его текст.';

  @override
  String get sampleThere => 'Этот текст уже есть.';

  @override
  String get sampleRemove => 'Убрать этот пример';

  @override
  String get templateOf => 'Шаблон для уведомлений';

  @override
  String get templateForm => 'Форма';

  @override
  String get templateText => 'Текст';

  @override
  String get templateRecognized => 'Что распознано';

  @override
  String get templateShop => 'Магазин';

  @override
  String get templateBalance => 'Остаток';

  @override
  String get templateNotFound => 'не найден';

  @override
  String templateAvailable(String amount) {
    return '$amount, доступно';
  }

  @override
  String templatePosted(String amount) {
    return '$amount, проведено';
  }

  @override
  String get templateIsHold => 'Заблокировано: банк ещё не провёл операцию';

  @override
  String get unreadTitle => 'Не распознано';

  @override
  String get unreadSkipped =>
      'В тексте есть слово из поля «Пропускать, если в тексте есть», поэтому это не операция.';

  @override
  String get unreadTooLong =>
      'Текст длиннее уведомления. Вставьте только его текст.';

  @override
  String unreadNotDone(String word) {
    return '«$word» говорит, что деньги не списаны и не зачислены. Такое уведомление операцией не станет.';
  }

  @override
  String get unreadNoAmount =>
      'Нет понятной суммы. Проверьте ниже, что стоит прямо перед ней и сразу после неё, или вставьте другое уведомление.';

  @override
  String get unreadWords =>
      'Vektor не знает этих слов и не угадывает. Нажмите на слово и скажите, что оно значит.';

  @override
  String get unreadNumbers =>
      'Есть ещё одно число, и непонятно, что оно значит. Такую операцию вы введёте вручную.';

  @override
  String unreadCurrency(String currency) {
    return 'Сумма не в валюте ваших счетов ($currency).';
  }

  @override
  String get unreadSign =>
      'Непонятно, это расход или поступление. Если об этом говорит какое-то слово, нажмите на него.';

  @override
  String get unreadSignNone =>
      'Непонятно, это расход или поступление. Такую операцию вы введёте вручную.';

  @override
  String get unreadUnclear =>
      'Понятно не всё, а неверная сумма хуже никакой. Такую операцию вы введёте вручную.';

  @override
  String get unreadSlow =>
      'Правило работает слишком долго. Упростите его в «Тексте».';

  @override
  String unreadShop(String name) {
    return '«$name» — название магазина';
  }

  @override
  String wordTitle(String word) {
    return 'Что значит «$word»?';
  }

  @override
  String get wordNotName => 'Не для имён';

  @override
  String get wordNotNameText =>
      'Для имени человека, названия магазина или улицы выберите первый ответ: тогда слово не сохранится. С любым другим ответом оно сохранится на сервере вместе с шаблоном.';

  @override
  String get wordAlways =>
      'Выбирайте только то, что слово значит в каждом уведомлении этого банка.';

  @override
  String get wordExpense => 'Деньги потрачены';

  @override
  String get wordIncome => 'Деньги пришли';

  @override
  String get wordNothing => 'Ничего о деньгах';

  @override
  String get wordsOwn => 'Ваши слова';

  @override
  String get wordsOwnText =>
      'Они сохраняются на сервере вместе с шаблоном, а в файл не попадают.';

  @override
  String wordRemove(String word) {
    return 'Убрать «$word»';
  }

  @override
  String get shopMarkTitle => 'Это название магазина?';

  @override
  String get shopMarkText =>
      'Vektor будет читать на этом месте любое название, даже написанное строчными буквами. Само название в шаблоне не сохраняется.';

  @override
  String get shopMarkWarning => 'Отказ можно принять за покупку';

  @override
  String get shopMarkWarningText =>
      'Если банк напишет на этом месте, что оплата не прошла, словами, которых Vektor не знает, она запишется как покупка.';

  @override
  String get shopMarkUse => 'Читать как магазин';

  @override
  String get shopMarkCancel => 'Не читать';

  @override
  String get shopAny => 'Любое название читается как магазин';

  @override
  String get shopAnyText =>
      'Даже написанное строчными буквами. Отказ, которого Vektor не знает, можно принять за покупку.';

  @override
  String get shopAnyUndo => 'Читать только явные названия';

  @override
  String get templateApp => 'Приложение';

  @override
  String get templateAppHint =>
      'Имя пакета приложения, например com.example.bank. На телефоне с Android его можно выбрать из списка.';

  @override
  String get templateAppMissing =>
      'Укажите, какое приложение присылает уведомления.';

  @override
  String get templateBefore => 'Прямо перед суммой';

  @override
  String get templateAfter => 'Сразу после суммы';

  @override
  String get templatePlaceHint =>
      'Например, знак валюты: в «Покупка 5,00 EUR» это «EUR» после суммы. Если его нет, оставьте пустым. Для остатка то же самое.';

  @override
  String get templateWhichBalance => 'Какой остаток';

  @override
  String get templateHoldIf => 'Сумма только заблокирована, если в тексте есть';

  @override
  String get templateSkipIf => 'Пропускать, если в тексте есть';

  @override
  String get templateWordsHint => 'Несколько слов через запятую.';

  @override
  String get templateByHand => 'Написано вручную. Меняйте в «Тексте».';

  @override
  String get templateJson => 'Текст шаблона';

  @override
  String get templateJsonHint =>
      'Для тех, кто знает регулярные выражения. Форма показывает тот же шаблон.';

  @override
  String get templateJsonWrong =>
      'Это не шаблон: проверьте скобки, кавычки и запятые.';

  @override
  String templateFieldsWrong(String fields) {
    return 'Исправьте: $fields.';
  }

  @override
  String get templateSave => 'Сохранить шаблон';

  @override
  String get templateSaved => 'Шаблон сохранён';

  @override
  String get templateLeave => 'Возможно, шаблон уже сохранён';

  @override
  String get templateGone => 'Этот шаблон удалён на другом устройстве';

  @override
  String get templateExport => 'Сохранить в файл';

  @override
  String get templateExportText =>
      'В файле будет только это. Ваших счетов, сумм, примеров и ваших слов в нём нет.';

  @override
  String get templateExportSave => 'Сохранить файл';

  @override
  String get templateExported => 'Файл сохранён';

  @override
  String get templateNotExported => 'Файл не сохранён';

  @override
  String get templateNotExportedText => 'Выберите другое место и повторите.';

  @override
  String get templateImportTitle => 'Загрузка шаблона';

  @override
  String get templateImportText =>
      'Для уведомлений. В файле нет счетов, сумм и текстов.';

  @override
  String get templateImportAccount => 'Для какого счёта';

  @override
  String get templateImportAccountMissing => 'Выберите счёт.';

  @override
  String get templateImportNoAccounts => 'Сначала добавьте счёт.';

  @override
  String get templateImportTry => 'Проверьте его на своём уведомлении';

  @override
  String get templateImportTryText =>
      'Его сделал другой человек. После загрузки откройте его и вставьте текст своего банка.';

  @override
  String get templateImportThere => 'Для этого приложения уже есть шаблон';

  @override
  String get templateImportThereText =>
      'На этом устройстве вместо него будет работать новый. Старый останется в списке.';

  @override
  String get templateImportAdd => 'Добавить шаблон';

  @override
  String get templateImported => 'Шаблон добавлен';

  @override
  String get templateImportBad => 'Шаблон не прочитан';

  @override
  String get templateImportBadText =>
      'Файл повреждён или создан другой версией. Ничего не изменилось.';

  @override
  String get templateImportAgain => 'Выбрать другой файл';

  @override
  String get templateDelete => 'Удалить шаблон';

  @override
  String get templateDeleteTitle => 'Удалить шаблон?';

  @override
  String get templateDeleteText =>
      'Записанные операции останутся. Новые уведомления этого приложения попадут в «Разбор» как нераспознанные. Примеры на этом устройстве тоже удалятся.';

  @override
  String get templateDeleted => 'Шаблон удалён';

  @override
  String get wordName => 'Название магазина или имя';

  @override
  String get nameTitle => 'Слово не сохраняется';

  @override
  String get nameNotSaved =>
      'Имена и названия не попадают в шаблон и не уходят на сервер.';

  @override
  String get nameNotFound => 'Здесь Vektor не может найти магазин';

  @override
  String get nameNotFoundText =>
      'Банк ставит его между другими словами, и непонятно, где кончается название. Такие операции вы введёте вручную. Попробуйте другое уведомление банка: порядок слов в нём может быть другим.';

  @override
  String get nameBack => 'Вернуться к шаблону';

  @override
  String unreadConflict(String expense, String income) {
    return '«$expense» — это расход, а «$income» — поступление.';
  }

  @override
  String unreadConflictIncome(String expense, String income) {
    return '«$expense» — это расход, а «$income» вы отметили как поступление. Если это ошибка, уберите слово ниже.';
  }

  @override
  String unreadConflictExpense(String expense, String income) {
    return '«$income» — это поступление, а «$expense» вы отметили как расход. Если это ошибка, уберите слово ниже.';
  }

  @override
  String unreadConflictBoth(String expense, String income) {
    return 'Вы отметили «$expense» как расход, а «$income» как поступление. Уберите одно из слов ниже.';
  }

  @override
  String templateUnread(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count примеров не распознаются',
      few: '$count примера не распознаются',
      one: '$count пример не распознаётся',
    );
    return '$_temp0';
  }

  @override
  String get templateUnreadText =>
      'Такие уведомления придётся вводить вручную.';

  @override
  String get templateCorrect => 'Исправить шаблон';

  @override
  String get templateSaveAnyway => 'Сохранить всё равно';

  @override
  String get templateNotSaved => 'Шаблон не сохранён';

  @override
  String get templateNotSavedText => 'То, что вы изменили, пропадёт.';

  @override
  String get templateTextFirst => 'Исправьте текст, чтобы вернуться к форме.';

  @override
  String get templateAppWrong =>
      'Имя должно быть вида com.example.bank. Проще сделать шаблон на телефоне с Android: там приложение выбирают из списка.';

  @override
  String get templateNotPortable => 'Шаблоном пока нельзя поделиться';

  @override
  String templateNotPortableText(String word) {
    return 'Ваше слово «$word» есть в правиле, написанном вручную. Уберите его из правила в «Тексте».';
  }

  @override
  String get templateSaveTitle => 'Сохранить шаблон?';

  @override
  String get assignTitle => 'Что это было?';

  @override
  String get assignPeople => 'Люди и непредвиденное';

  @override
  String assignPeopleLeft(String amount) {
    return 'в этом периоде осталось $amount';
  }

  @override
  String get assignOwn => 'Между своими счетами';

  @override
  String get assignArchived =>
      'Счёт в архиве: ответ учтётся, когда счёт восстановлен';

  @override
  String get assignPayout => 'Выплата';

  @override
  String get assignPayoutNote => 'Откроется подтверждение';

  @override
  String get assignIncomeNote => 'Войдёт в «можно потратить»';

  @override
  String get assignSavings => 'В копилку или подушку';

  @override
  String get assignElse => 'Что-то другое';

  @override
  String get assignChange => 'Изменить, что это было';

  @override
  String get assignSay => 'Сказать, что это было';

  @override
  String get assignSaved => 'Сохранено';

  @override
  String assignReserveBecomes(String amount) {
    return 'Резерв станет $amount.';
  }

  @override
  String get assignWhichEvent => 'Какое событие?';

  @override
  String get assignWhichPayment => 'Какой платёж?';

  @override
  String assignEventEffect(String planned, String spent) {
    return 'Ожидалось $planned, потрачено $spent';
  }

  @override
  String get assignPaid => 'Платёж станет оплаченным';

  @override
  String get assignPaidText => 'Даже если сумма отличается от плана.';

  @override
  String get assignMissing => 'Выберите, что это было.';

  @override
  String get assignOneSide => 'Видна только одна сторона';

  @override
  String get assignCameTo => 'Пришли на счёт';

  @override
  String get assignLeft => 'Ушли со счёта';

  @override
  String get assignOtherLater =>
      'Если вторая сторона появится позже, получится один перевод.';

  @override
  String get assignRefused => 'Не получилось сохранить';

  @override
  String get assignRefusedText =>
      'План или операция с тех пор изменились. Вернитесь и выберите снова.';

  @override
  String get assignClosed => 'Ей оплачен платёж закрытого периода';

  @override
  String get assignClosedText =>
      'То, что посчитано в закрытом периоде, остаётся.';

  @override
  String get transactionPeople => 'на людей и непредвиденное';

  @override
  String get transactionPayout => 'выплата';

  @override
  String reviewDoneAs(String amount, String what) {
    return '$amount: $what';
  }

  @override
  String assignFromLine(String amount) {
    return '$amount из суммы на период';
  }

  @override
  String assignFromReserve(String amount) {
    return '$amount из резерва';
  }

  @override
  String assignUncovered(String amount) {
    return 'не покрыто $amount';
  }

  @override
  String wordIsName(String word) {
    return '«$word» это название: такие операции вводите вручную или вставьте другой пример.';
  }

  @override
  String get assignPaymentsHidden => 'Нет в списке';

  @override
  String get assignPaymentsMarked => 'Все платежи уже отмечены';

  @override
  String assignPaymentHidden(String name, String state) {
    return '$name: $state.';
  }

  @override
  String get assignPaidElse => 'Оплачен другой операцией';

  @override
  String get assignPaymentsHiddenText =>
      'Чтобы выбрать такой платёж, сначала отметьте его неоплаченным в разделе «План».';

  @override
  String get assignNothingToChoose => 'Выбирать не из чего.';

  @override
  String get sampleChoose => 'Выберите уведомление';

  @override
  String get samplePaste => 'Или вставьте текст';

  @override
  String get savedTitle => 'Сохранённые на этом устройстве';

  @override
  String get savedDays => 'За последние 90 дней.';

  @override
  String get savedMore => 'Показать ещё';

  @override
  String get templateRerun =>
      'Сохранить и повторить на сохранённых уведомлениях';

  @override
  String get rerunTitle => 'Повторный прогон';

  @override
  String get rerunRunning => 'Читаю сохранённые уведомления';

  @override
  String rerunNew(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count новых операций',
      few: '$count новые операции',
      one: '$count новая операция',
      zero: 'Новых операций нет',
    );
    return '$_temp0';
  }

  @override
  String get rerunText =>
      'Из уведомлений, сохранённых на этом устройстве за последние 90 дней.';

  @override
  String get rerunWaiting => 'Отправятся, когда появится соединение';

  @override
  String get rerunLeft => 'Ушли из «Разбора»';

  @override
  String get rerunKnown => 'Записаны раньше, не изменены';

  @override
  String get rerunDismissed => 'Отклонены раньше, не изменены';

  @override
  String get rerunUnread => 'Всё ещё не распознаны';

  @override
  String get rerunReview => 'Перейти в «Разбор»';

  @override
  String get rerunDone => 'Готово';

  @override
  String get rerunBack => 'Вернуться к шаблону';

  @override
  String get rerunNone => 'На этом устройстве нет сохранённых уведомлений';

  @override
  String get rerunNoneText => 'Повторите на телефоне, который их поймал.';

  @override
  String get rerunNotChosen => 'Это устройство больше не читает это приложение';

  @override
  String get rerunNotChosenText =>
      'Шаблон сохранён. Из сохранённых уведомлений ничего не запишется, пока приложение снова не читается.';

  @override
  String get rerunNoAccount => 'У этого приложения нет счёта';

  @override
  String get rerunNoAccountText =>
      'Шаблон сохранён. Выберите счёт, и сохранённые уведомления прочитаются.';

  @override
  String get rerunFailed => 'Прочитано не всё';

  @override
  String get rerunFailedText =>
      'Что уже записано, останется, и дважды ничего не запишется.';

  @override
  String get unrecognizedTitle => 'Нераспознанное уведомление';

  @override
  String get unrecognizedUnbound => 'Не привязано к счёту';

  @override
  String get unrecognizedHere => 'Текст есть только на этом устройстве.';

  @override
  String get unrecognizedGone => 'Текста уже нет на этом устройстве.';

  @override
  String unrecognizedElsewhere(String name) {
    return 'Текст на устройстве $name';
  }

  @override
  String get unrecognizedCreate => 'Создать шаблон из этого текста';

  @override
  String get unrecognizedCorrect => 'Исправить шаблон';

  @override
  String get unrecognizedDismiss => 'Отклонить';

  @override
  String get unrecognizedEnter => 'Ввести вручную';

  @override
  String get unrecognizedDismissed => 'Отклонено, ничего не записано';

  @override
  String get unrecognizedEntered => 'Введено вручную';

  @override
  String get unrecognizedRun => 'Сохранить и повторить';

  @override
  String get unrecognizedDismissTitle => 'Отклонить уведомление?';

  @override
  String get unrecognizedDismissExpense =>
      'Расход не будет записан, вернуть нельзя.';

  @override
  String get unrecognizedDismissText =>
      'Ничего не будет записано, вернуть нельзя.';

  @override
  String get sources => 'Уведомления банков';

  @override
  String get sourcesNoneShort => 'Не подключены';

  @override
  String sourcesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Читаются $count приложения',
      many: 'Читаются $count приложений',
      few: 'Читаются $count приложения',
      one: 'Читается $count приложение',
    );
    return '$_temp0';
  }

  @override
  String get sourcesAndroidShort => 'Только на Android';

  @override
  String get sourcesThisPhone => 'Этот телефон';

  @override
  String get sourcesNone => 'Банковские приложения не подключены';

  @override
  String get sourcesNoneText =>
      'Остатки и покупки могут приходить из уведомлений вашего банка.';

  @override
  String get sourcesConnect => 'Подключить';

  @override
  String get sourcesConnectAnother => 'Подключить ещё приложение';

  @override
  String get sourcesOff => 'Уведомления банков не читаются';

  @override
  String get sourcesOffText =>
      'На этом телефоне у Vektor нет доступа к уведомлениям.';

  @override
  String get sourcesRestore => 'Восстановить';

  @override
  String get sourcesEachPhone => 'У каждого телефона свой список приложений.';

  @override
  String get sourcesAndroid =>
      'Автоввод из уведомлений доступен только на Android';

  @override
  String get sourcesAndroidText =>
      'На этом устройстве можно импортировать выписку или ввести операции вручную. То, что Vektor прочитает на телефоне с Android, появится и здесь.';

  @override
  String get sourceRead => 'читается';

  @override
  String get sourceNotRead => 'не читается';

  @override
  String get sourceLast => 'Последнее уведомление';

  @override
  String get sourceNever => 'ещё не было';

  @override
  String silenceTitle(String app, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return 'От «$app» нет уведомлений $_temp0';
  }

  @override
  String get silenceText => 'Проверьте доступ или введите остаток.';

  @override
  String get silenceCheck => 'Проверить доступ';

  @override
  String get silenceHide => 'Скрыть до следующего уведомления';

  @override
  String get silenceHidden =>
      'Предупреждение о молчании скрыто до следующего уведомления.';

  @override
  String sourceSilent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return 'молчит $_temp0';
  }

  @override
  String get sourceSilenceDays => 'Предупредить, если молчит';

  @override
  String sourceDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дня',
      many: '$count дней',
      few: '$count дня',
      one: '$count день',
    );
    return '$_temp0';
  }

  @override
  String crowdedTitle(String app) {
    return 'Уберите уведомления «$app»';
  }

  @override
  String crowdedText(int count) {
    return 'На телефоне их уже $count. Смахните их в шторке уведомлений. Android хранит не больше 50 от одного приложения, покупки сверх этого теряются.';
  }

  @override
  String get sourceNoAccount => 'Не привязано к счёту';

  @override
  String get sourceNoAccountText =>
      'Его уведомления ждут в разборе, пока вы не выберете счёт.';

  @override
  String get sourceNoTemplate => 'шаблона пока нет';

  @override
  String get sourceGone => 'Этого приложения больше нет на телефоне.';

  @override
  String get sourceDroppedText =>
      'Они похожи на сообщение с одноразовым кодом, или в них есть слова, которые пропускает шаблон. Их тексты не сохранены. Если какой-то покупки не хватает, введите её вручную.';

  @override
  String get sourceTitle => 'Источник уведомлений';

  @override
  String get sourceAccount => 'Счёт';

  @override
  String get sourceTemplate => 'Шаблон';

  @override
  String get sourceTemplateNone => 'Без шаблона';

  @override
  String get sourceTemplateNoneText =>
      'Уведомления попадут в разбор. Сделайте шаблон из первого, и следующие прочитаются сами.';

  @override
  String get sourceTemplateSame => 'Шаблон этого приложения';

  @override
  String sourceTemplateNumber(int number) {
    return 'Шаблон $number';
  }

  @override
  String get sourceConnected => 'Подключено';

  @override
  String get sourceAccountMissing => 'Выберите счёт.';

  @override
  String get sourceChooseAccount => 'Выбрать счёт';

  @override
  String get sourceSaved => 'Сохранено';

  @override
  String get sourceStop => 'Не читать это приложение';

  @override
  String get sourceStopTitle => 'Больше не читать это приложение?';

  @override
  String get sourceStopText =>
      'Новые уведомления не будут читаться. Записанные операции останутся. Сохранённые тексты останутся на этом телефоне, пока им не исполнится 90 дней.';

  @override
  String get sourceStopAction => 'Не читать';

  @override
  String get sourceStopped => 'Приложение больше не читается';

  @override
  String get connectRead => 'Что прочитает приложение';

  @override
  String get connectReadChosen =>
      'Только уведомления банков, которые вы выберете.';

  @override
  String get connectReadHere => 'Разбираются они на этом телефоне.';

  @override
  String get connectReadKept =>
      'Исходный текст хранится только на этом телефоне, 90 дней.';

  @override
  String get connectReadServer =>
      'Сервер получает готовые операции и список читаемых приложений: название и пакет. О нераспознанном уведомлении он получает только отметку, без текста.';

  @override
  String get connectNotNow => 'Не сейчас';

  @override
  String get connectOpenSettings => 'Открыть настройки';

  @override
  String get connectDone => 'Готово, дальше';

  @override
  String get connectRestricted => 'Разрешите ограниченные настройки';

  @override
  String get connectRestricted1 =>
      'Откройте страницу этого приложения в настройках телефона.';

  @override
  String get connectRestricted2 => 'Нажмите на три точки вверху.';

  @override
  String get connectRestricted3 =>
      'Выберите «Разрешить ограниченные настройки».';

  @override
  String get connectRestrictedWhy => 'Зачем это нужно';

  @override
  String get connectRestrictedWhyText =>
      'Приложение установлено из файла, а не из магазина.';

  @override
  String get connectRestrictedNone => 'Такого пункта нет?';

  @override
  String get connectRestrictedNoneText =>
      'Переходите к следующему шагу. Если телефон не даст включить там Vektor, вернитесь сюда: после этого пункт появится.';

  @override
  String get connectAccess => 'Дайте доступ к уведомлениям';

  @override
  String get connectAccess1 =>
      'Откройте список приложений с доступом к уведомлениям.';

  @override
  String get connectAccess2 => 'Включите Vektor.';

  @override
  String get connectAccess3 => 'Вернитесь сюда.';

  @override
  String get connectAccessWarning => 'Телефон предупредит вас';

  @override
  String get connectAccessWarningText =>
      'Он скажет, что Vektor сможет читать все уведомления. Vektor читает и хранит только уведомления выбранных приложений. Забрать доступ можно в том же списке в любой момент.';

  @override
  String get connectNotGranted => 'Доступ не дан';

  @override
  String get connectNotGrantedText =>
      'Подключение остановилось на этом шаге. Включите Vektor в списке. Если телефон не даёт, сначала разрешите ограниченные настройки.';

  @override
  String get connectGranted => 'Доступ дан';

  @override
  String get connectGrantedText =>
      'Теперь телефон не должен усыплять приложение.';

  @override
  String get connectCheckText =>
      'Vektor может читать уведомления. Проверьте и остальное.';

  @override
  String get connectCheck1 =>
      'Уведомления включены в приложении банка, а в настройках телефона разрешены для него.';

  @override
  String get connectCheck2 =>
      'Телефон не усыпляет Vektor: экономия батареи для него отключена, автозапуск разрешён.';

  @override
  String get connectCheck3 =>
      'Если вы не пользуетесь этой картой, скройте предупреждение до следующего уведомления.';

  @override
  String get connectOpenVektor => 'Открыть настройки Vektor';

  @override
  String get connectAwake => 'Не давайте приложению уснуть';

  @override
  String get connectAwake1 => 'Отключите для Vektor экономию батареи.';

  @override
  String get connectAwake2 =>
      'Разрешите автозапуск, если на телефоне есть такая настройка.';

  @override
  String get connectAwakeHint => 'Где это найти';

  @override
  String get connectAwakeHintText =>
      'Обычно: Батарея, «Без ограничений».\nXiaomi, Redmi, POCO: «Автозапуск», и Контроль активности, «Нет ограничений».\nHuawei, Honor: Батарея, Запуск приложений, управление вручную.';

  @override
  String get connectChoose => 'Выберите приложения банков';

  @override
  String get connectChooseNone => 'Выберите хотя бы одно приложение.';

  @override
  String get connectAppMissing =>
      'Банка нет в списке? Сначала установите его приложение на этот телефон и войдите в него.';

  @override
  String get connectAppsFailed => 'Не удалось получить список приложений';

  @override
  String connectAccountOf(String app) {
    return 'Выберите счёт для $app.';
  }

  @override
  String get connectAsks =>
      'Потом телефон может спросить, можно ли Vektor показывать уведомления. Это нужно, только чтобы предупредить, если банк замолчит. Всё остальное работает и без этого.';

  @override
  String connectReadApps(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Читать $count приложения',
      many: 'Читать $count приложений',
      few: 'Читать $count приложения',
      one: 'Читать $count приложение',
    );
    return '$_temp0';
  }

  @override
  String get setupNotifications => 'Пусть остаток обновляется сам';

  @override
  String get setupNotificationsText =>
      'Приложение может читать уведомления вашего банка. Тогда повседневные покупки не нужно вводить совсем.';

  @override
  String get setupNotificationsNote =>
      'Только приложения, которые вы выберете, и тексты остаются на этом телефоне. Можно позже: «Ещё», «Уведомления банков».';

  @override
  String get setupNotificationsConnect => 'Подключить уведомления';

  @override
  String get setupNotificationsSkip => 'Пропустить';

  @override
  String sourceDropped(int count) {
    return 'Пропущено уведомлений за 90 дней: $count';
  }

  @override
  String get sourceDroppedShort => 'коды и пропускаемые слова';

  @override
  String get sourceGoneText =>
      'Если оно не нужно, выберите «Не читать это приложение».';

  @override
  String get sourcesNoAccess => 'Нет доступа';

  @override
  String get sourcesSavedNoAccess =>
      'Сохранено. У Vektor нет доступа к уведомлениям';

  @override
  String get sourcesAccessLeft => 'У Vektor остался доступ к уведомлениям';

  @override
  String get sourcesAccessLeftText =>
      'Без выбранных приложений ничего не читается. Чтобы забрать доступ, выключите Vektor в списке на телефоне.';

  @override
  String get statementTitle => 'Импорт выписки';

  @override
  String get statementEntryText => 'Операции из файла вашего банка';

  @override
  String get statementChoose => 'Выберите файл из банка';

  @override
  String get statementFormats =>
      'CSV, PDF, PDF с вложениями или подписанный файл .p7s. Не больше 20 МБ и 10 000 строк.';

  @override
  String get statementAccount => 'Операции попадут на счёт';

  @override
  String get statementChooseFile => 'Выбрать файл';

  @override
  String get statementPrivacy => 'Файл остаётся на этом устройстве';

  @override
  String get statementPrivacyText =>
      'На сервер уходят только операции с их текстами целиком, остаток и имя файла. В них бывают имена и номера счетов.';

  @override
  String get statementBefore => 'Импортировано раньше';

  @override
  String statementLines(String date, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count строк',
      few: '$count строки',
      one: '$count строка',
    );
    return '$date, $_temp0';
  }

  @override
  String get statementOffline => 'Импорт заработает, когда появится связь.';

  @override
  String get statementChange => 'Сменить';

  @override
  String get statementChangeSpoken => 'Выбрать другой файл';

  @override
  String get statementReading => 'Читаем файл';

  @override
  String get statementReadingText => 'Большой файл может занять до минуты.';

  @override
  String get statementCancel => 'Отменить';

  @override
  String get statementPassword => 'Пароль файла';

  @override
  String get statementPasswordHint =>
      'Он не сохраняется: его вводят при каждом импорте.';

  @override
  String get statementPasswordWrong => 'Неверный пароль. Ничего не записано.';

  @override
  String get statementPasswordMissing => 'Введите пароль.';

  @override
  String get statementPasswordOpen => 'Открыть файл';

  @override
  String get statementNoTemplate => 'Ни один шаблон не подошёл к файлу';

  @override
  String get statementNoTemplateText => 'Выберите, по какому его прочитать.';

  @override
  String get statementNoTemplates =>
      'Шаблон говорит, в каком столбце дата, сумма и название. Для выписок у вас пока нет ни одного.';

  @override
  String get statementTooLarge =>
      'Файл слишком большой: не больше 20 МБ и 10 000 строк, выгрузите период короче';

  @override
  String get statementNothing => 'Ничего не записано.';

  @override
  String statementUnreadable(String reason) {
    return 'Не удалось прочитать файл: $reason';
  }

  @override
  String get statementReasonTooLarge => 'внутри слишком много данных';

  @override
  String get statementReasonTimeout => 'чтение идёт слишком долго';

  @override
  String get statementReasonDamaged => 'он повреждён';

  @override
  String get statementReasonFailed => 'приложение не смогло его открыть';

  @override
  String get statementReasonProtection => 'приложение не знает такой защиты';

  @override
  String get statementReasonNoContent => 'в нём есть подпись, но нет выписки';

  @override
  String get statementReasonTemplate => 'шаблон для другого файла';

  @override
  String statementAlready(String date) {
    return 'Этот файл уже импортирован: $date';
  }

  @override
  String get statementAlreadyText => 'Новых операций не появится.';

  @override
  String get statementSignature => 'Подпись неверна';

  @override
  String get statementSignatureText =>
      'Файл могли изменить после того, как банк его подписал.';

  @override
  String get statementUnverified => 'Подпись нельзя проверить';

  @override
  String get statementSignatureUnknown => 'Приложение не знает такой подписи.';

  @override
  String get statementSignatureWeak => 'Она старого вида, её можно подделать.';

  @override
  String get statementSignatureNobody => 'В файле не сказано, чья это подпись.';

  @override
  String get statementSignatureNone =>
      'Файл выглядит как подписанный, но подписи в нём нет.';

  @override
  String get statementAnyway => 'Всё равно прочитать';

  @override
  String get statementCheck => 'Проверьте выписку';

  @override
  String get statementChecking => 'Проверяем';

  @override
  String statementRead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'строк прочитано',
      few: 'строки прочитаны',
      one: 'строка прочитана',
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
    return 'Новых на $amount';
  }

  @override
  String statementNew(int count) {
    return 'Новые $count';
  }

  @override
  String statementNewNote(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Они будут записаны. $count из них будут ждать в «Разборе».',
      few: 'Они будут записаны. $count из них будут ждать в «Разборе».',
      one: 'Они будут записаны. $count из них будет ждать в «Разборе».',
      zero: 'Они будут записаны.',
    );
    return '$_temp0';
  }

  @override
  String get statementNoNew => 'Нового в файле нет.';

  @override
  String statementKnown(int count) {
    return 'Известные $count';
  }

  @override
  String get statementKnownNote =>
      'Они уже записаны и второй раз не добавятся.';

  @override
  String statementSame(int count) {
    return 'Повтор? $count';
  }

  @override
  String get statementSameNote =>
      'Они похожи на операции, которые уже есть. После импорта скажите в «Разборе», одно ли это и то же.';

  @override
  String statementHold(int count) {
    return 'Была блокировка $count';
  }

  @override
  String get statementHoldNote =>
      'Банк раньше блокировал эти деньги, а теперь списал. После импорта скажите в «Разборе», одно ли это и то же.';

  @override
  String statementMore(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Показать ещё $count',
    );
    return '$_temp0';
  }

  @override
  String get statementLeftOut => 'Не прочитано, импортировано не будет';

  @override
  String statementLine(int number, String reason) {
    return 'строка $number: $reason';
  }

  @override
  String get statementLineNoAmount => 'нет суммы';

  @override
  String get statementLineZero => 'сумма 0';

  @override
  String get statementLineCurrency => 'другая валюта';

  @override
  String get statementLineNoDate => 'дата не распознана';

  @override
  String get statementLineCells => 'столбцы в строке сбились, сумма непонятна';

  @override
  String get statementLineBalance =>
      'остаток после неё не сходится, сумма может быть неверной';

  @override
  String get statementLineFuture => 'дата в будущем';

  @override
  String statementBalance(String date, String amount) {
    return 'Остаток на конец $date: $amount';
  }

  @override
  String get statementBalanceNote =>
      'Если это самый свежий остаток счёта, приложение считает от него. Разница, которую оно не может объяснить, уйдёт в повседневные траты, а большая – в «Разбор».';

  @override
  String get statementNoBalance => 'Остатка в файле нет';

  @override
  String get statementNoBalanceNote =>
      'Деньги на счёте изменятся только на новые операции, которые позже его последнего остатка.';

  @override
  String get statementImport => 'Импортировать';

  @override
  String get statementImportRest => 'Импортировать остальное';

  @override
  String get statementImporting => 'Импортируем';

  @override
  String get statementMaybe =>
      'Выписка, возможно, уже импортирована. Повторите: дважды ничего не запишется.';

  @override
  String get statementLeave => 'Выписка, возможно, уже импортирована';

  @override
  String get statementLeaveText =>
      'Когда появится связь, поищите файл в «Импортировано раньше».';

  @override
  String get statementEmpty => 'Импортировать нечего';

  @override
  String get statementEmptyText => 'Шаблон не нашёл в этом файле операций.';

  @override
  String get statementAllIncome => 'Все суммы – доходы';

  @override
  String get statementAllIncomeText =>
      'Если здесь были расходы, шаблон читает файл неверно: не импортируйте его.';

  @override
  String statementStatus(String name) {
    return 'В файле есть столбец «$name»';
  }

  @override
  String get statementStatusText =>
      'Приложение его не учитывает: каждая строка импортируется как завершённая операция. Проверьте, что среди них нет отклонённых и незавершённых.';

  @override
  String get statementOthers => 'В файле несколько выписок';

  @override
  String get statementOthersText => 'Прочитана только первая.';

  @override
  String get statementNoYear => 'В датах файла нет года';

  @override
  String get statementNoYearText =>
      'Приложение берёт последний подходящий год. Если выписка старше, не импортируйте её.';

  @override
  String get statementDone => 'Импорт завершён';

  @override
  String statementRecorded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Записано $count операций',
      few: 'Записаны $count операции',
      one: 'Записана $count операция',
      zero: 'Новых операций нет',
    );
    return '$_temp0';
  }

  @override
  String statementKnownDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count уже были записаны.',
      few: '$count уже были записаны.',
      one: '$count уже была записана.',
    );
    return '$_temp0';
  }

  @override
  String get statementDoneText => 'Они видны в истории счёта.';

  @override
  String statementReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count операций ждут разбора',
      few: '$count операции ждут разбора',
      one: '$count операция ждёт разбора',
    );
    return '$_temp0';
  }

  @override
  String statementReviewSame(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count возможных повторов ждут разбора',
      few: '$count возможных повтора ждут разбора',
      one: '$count возможный повтор ждёт разбора',
    );
    return '$_temp0';
  }

  @override
  String statementReviewHold(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count блокировок и их списания ждут разбора',
      few: '$count блокировки и их списания ждут разбора',
      one: '$count блокировка и её списание ждут разбора',
    );
    return '$_temp0';
  }

  @override
  String statementBalanceOn(String date) {
    return 'Остаток на $date';
  }

  @override
  String get statementUnreadLines => 'Строк не прочитано';

  @override
  String get statementToFeed => 'К ленте';

  @override
  String get statementAgain => 'Импортировать другой файл';

  @override
  String statementSizeKb(int size) {
    return '$size КБ';
  }

  @override
  String statementSizeMb(int size) {
    return '$size МБ';
  }

  @override
  String get statementSaved => 'Что сервер сохранит при импорте';

  @override
  String statementSavedText(String name) {
    return 'Тексты прочитанных строк, в том числе с именами и номерами счетов, номера, которые даёт им банк, остаток, имя файла «$name», первый и последний день, число строк и отпечаток файла, по которому тот же файл узнаётся снова. Сам файл не отправляется.';
  }

  @override
  String get statementLeaveTitle => 'Закрыть импорт?';

  @override
  String get statementLeftOutText => 'Если это операции, введите их вручную.';

  @override
  String statementBalanceNew(String now, String amount, String date) {
    return 'Сейчас на счёте $now. После импорта приложение считает, что на конец $date на нём $amount. Разницу, которую оно не может объяснить, оно отнесёт к повседневным тратам, крупную отправит в «Разбор».';
  }

  @override
  String statementBalanceOld(String now) {
    return 'У счёта есть более новый остаток, импорт его не изменит: $now.';
  }

  @override
  String statementBalanceKept(String now) {
    return 'Импорт не изменит остаток на счёте: $now.';
  }

  @override
  String statementBalanceLater(String now, String date) {
    return 'Сейчас на счёте $now. Только новые операции после $date его изменят.';
  }

  @override
  String get statementWasLeftOut => 'Не прочитано и не импортировано';

  @override
  String get statementUnchecked => 'Выписка ещё не проверена';

  @override
  String get statementUncheckedText =>
      'Нажмите «Повторить», чтобы увидеть, что в ней нового.';

  @override
  String get templateForNotifications => 'Для уведомлений';

  @override
  String get templateForNotificationsText =>
      'Приложение читает их на этом телефоне';

  @override
  String get templateForStatements => 'Для выписок';

  @override
  String get templateForStatementsText => 'Файлы CSV или PDF из банка';

  @override
  String get templateOfStatements => 'Шаблон для выписок';

  @override
  String templateStatementRow(String type) {
    return 'Выписки, $type';
  }

  @override
  String get statementCreateTemplate => 'Создать шаблон';

  @override
  String get statementFixTemplate => 'Исправить шаблон';

  @override
  String get statementSampleTitle => 'Выберите выписку';

  @override
  String get statementSampleText =>
      'Возьмите любую выписку этого банка: по ней составляется шаблон, и сразу видно, что из неё прочитано.';

  @override
  String get statementSamplePrivate =>
      'Сохраняется только шаблон: где в файле дата, сумма и название и по чему файл узнаётся.';

  @override
  String get statementSampleNoText => 'В этом файле нет текста';

  @override
  String get statementSampleNoTextHint =>
      'Возможно, это скан. Скачайте выписку из банка в CSV или PDF.';

  @override
  String get statementSampleNone =>
      'Выберите выписку, чтобы увидеть, что из неё прочитано.';

  @override
  String get statementSampleChoose => 'Выбрать файл для примера';

  @override
  String get statementSampleAnother => 'Другой файл для примера';

  @override
  String get statementTrialMissing =>
      'Заполните отмеченные поля, и станет видно, что прочитано.';

  @override
  String get statementTrialLines => 'Строки';

  @override
  String statementTrialCount(int read, int unread) {
    return 'прочитано $read, не прочитано $unread';
  }

  @override
  String statementTrialReason(int count, String reason) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count строк',
      few: '$count строки',
      one: '$count строка',
    );
    return '$_temp0: $reason';
  }

  @override
  String statementTrialBalanceOn(String date) {
    return 'Остаток на $date';
  }

  @override
  String get statementTrialNoBalance => 'не прочитан';

  @override
  String get statementTrialOther => 'Шаблон не узнает этот файл';

  @override
  String get statementTrialOtherText => 'Проверьте, по чему он узнаёт файл.';

  @override
  String get statementTrialBalance => 'Столбец остатка, возможно, не подходит';

  @override
  String statementTrialBalanceText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Без него читается $count строк.',
      few: 'Без него читаются $count строки.',
      one: 'Без него читается $count строка.',
    );
    return '$_temp0 Но тогда остаток на счёте из файла не возьмётся.';
  }

  @override
  String get statementTrialBalanceOff => 'Не читать остаток';

  @override
  String get statementTrialAllIncomeText =>
      'Если здесь были расходы, измените, что означает минус, или выберите другой столбец.';

  @override
  String get statementFormNothing => 'Из этого файла пока ничего не прочитано.';

  @override
  String get statementFieldName => 'Название в списке';

  @override
  String get statementFieldNameHint =>
      'Например, название банка. В файл при выгрузке оно не попадает.';

  @override
  String get statementFieldNameWrong => 'Название слишком длинное.';

  @override
  String get statementFieldType => 'Тип файла';

  @override
  String get statementFieldHeader => 'Узнавать по строке с названиями столбцов';

  @override
  String get statementFieldNoHeader => 'Такой строки в файле нет';

  @override
  String get statementFieldPage => 'Узнавать по тексту на странице 1';

  @override
  String get statementFieldPageHint =>
      'Текст, который одинаков во всех выписках этого банка, например заголовок. Не ваше имя и не номер: он сохранится на сервере и попадёт в выгруженный файл.';

  @override
  String get statementFieldFileName => 'И по части имени файла';

  @override
  String get statementFieldFileNameHint =>
      'Та часть, что одинакова каждый месяц. Можно оставить пустым, если файл узнаётся по тексту внутри.';

  @override
  String statementFieldFileNameOf(String name) {
    return 'Этот файл называется «$name». Введите часть, которая одинакова каждый месяц. Можно оставить пустым, если файл узнаётся по тексту внутри.';
  }

  @override
  String get statementFieldMark =>
      'Слишком длинно, или в тексте длинный номер, например карты. Возьмите часть без него.';

  @override
  String get statementFieldEncoding => 'Кодировка';

  @override
  String get statementFieldSeparator => 'Разделитель';

  @override
  String get statementSemicolon => '; точка с запятой';

  @override
  String get statementComma => ', запятая';

  @override
  String get statementTab => 'табуляция';

  @override
  String get statementPoint => '. точка';

  @override
  String get statementFieldDecimal => 'Дробная часть после';

  @override
  String get statementFieldDates => 'Формат даты';

  @override
  String get statementDateLetters => 'ДМГ';

  @override
  String get statementFieldDate => 'Дата';

  @override
  String get statementFieldDescription => 'Описание';

  @override
  String get statementFieldDescriptionText =>
      'Тексты этих столбцов соединяются в том порядке, в каком вы их выбираете.';

  @override
  String get statementFieldAmounts => 'Суммы записаны';

  @override
  String get statementAmountsOne => 'в одном столбце';

  @override
  String get statementAmountsTwo => 'расходы и доходы отдельно';

  @override
  String get statementFieldAmount => 'Сумма';

  @override
  String get statementFieldSign => 'Расход записан';

  @override
  String get statementSignMinus => 'с минусом';

  @override
  String get statementSignPlus => 'без минуса';

  @override
  String get statementFieldExpense => 'Расходы';

  @override
  String get statementFieldIncome => 'Доходы';

  @override
  String get statementFieldCurrency => 'Валюта';

  @override
  String get statementFieldCurrencyHint =>
      'С ней читаются только строки в валюте счёта.';

  @override
  String get statementFieldBankId => 'Номер операции в банке';

  @override
  String get statementFieldBankIdHint =>
      'Помогает не записать операцию дважды.';

  @override
  String get statementFieldNone => 'нет такого столбца';

  @override
  String get statementFieldBalance => 'Остаток';

  @override
  String get statementBalanceNone => 'не читать';

  @override
  String get statementBalanceColumn => 'в столбце';

  @override
  String get statementBalanceText => 'после текста';

  @override
  String get statementFieldBalanceColumn => 'Столбец остатка';

  @override
  String get statementFieldBalanceLine => 'Самая новая строка';

  @override
  String get statementBalanceFirst => 'вверху';

  @override
  String get statementBalanceLast => 'внизу';

  @override
  String get statementFieldBalanceAfter => 'Текст перед остатком';

  @override
  String get statementFieldBalanceAfterHint => 'Например, «Исходящий остаток».';

  @override
  String get statementFieldMissing => 'Заполните это поле.';

  @override
  String statementColumn(int number) {
    return 'столбец $number';
  }

  @override
  String statementColumnNamed(int number, String name) {
    return 'столбец $number, $name';
  }

  @override
  String get statementColumnEmpty => 'пусто';

  @override
  String statementColumnHas(String samples) {
    return 'В нём: $samples';
  }

  @override
  String get statementColumnsDone => 'Готово';

  @override
  String get statementPageTitle => 'Отметьте столбцы';

  @override
  String get statementPageText =>
      'Передвиньте линии между столбцами, затем скажите, что в каждом.';

  @override
  String get statementPageLeft => 'Линию левее';

  @override
  String get statementPageRight => 'Линию правее';

  @override
  String get statementPageAdd => 'Разделить столбец';

  @override
  String get statementPageRemove => 'Соединить с предыдущим';

  @override
  String get statementExportText =>
      'В файле только это. Проверьте, что в нём нет вашего имени и номеров.';

  @override
  String get statementTemplateDelete =>
      'Записанные операции останутся. Для следующей выписки этого банка понадобится другой шаблон.';

  @override
  String get statementJsonHint =>
      'Форма показывает тот же шаблон. Число столбцов всегда берётся из файла.';

  @override
  String get statementFormSample =>
      'Выберите файл для примера: из него берётся число столбцов.';

  @override
  String statementTrialColumns(int now, int was) {
    String _temp0 = intl.Intl.pluralLogic(
      now,
      locale: localeName,
      other: 'В файле $now столбцов',
      few: 'В файле $now столбца',
      one: 'В файле $now столбец',
    );
    return '$_temp0, а шаблон сделан для $was';
  }

  @override
  String get statementTrialColumnsText =>
      'Если сохранить, шаблон будет читать такие файлы, как этот, а прежние может не прочитать.';

  @override
  String statementFormFields(String fields) {
    return 'Заполните: $fields.';
  }

  @override
  String statementFormFieldsMore(String fields, int count) {
    return 'Заполните: $fields и ещё $count.';
  }

  @override
  String statementFormOtherCurrency(String currency) {
    return 'Все строки в другой валюте. Счёт – в $currency.';
  }

  @override
  String get statementCurrencies => 'В файле несколько столбцов с валютой';

  @override
  String statementCurrenciesText(String currency) {
    return 'Выберите столбец с суммами в $currency, валюте счёта, и столбец с валютой этих сумм.';
  }

  @override
  String get statementFormMore => 'Дополнительно';

  @override
  String get statementPageWide =>
      'Таблица шире экрана: подвиньте её вбок, чтобы увидеть остальное.';

  @override
  String get statementFieldBalanceSeen =>
      'Похоже, в файле есть столбец остатка. С ним приложение замечает строки, в которых съехали ячейки.';

  @override
  String get statementFieldNoFile =>
      'Чтобы изменить столбцы, выберите файл для примера.';

  @override
  String get statementFieldHeaderHint =>
      'Этот текст сохранится на сервере и попадёт в выгруженный файл. Выберите строку с названиями столбцов, а не с вашим именем или номером.';

  @override
  String get statementHeaderOwn =>
      'Проверьте, нет ли здесь вашего имени или номера счёта';

  @override
  String statementHeaderOwnText(String none) {
    return 'Если строки с названиями столбцов нет, выберите «$none».';
  }

  @override
  String get archive => 'Архив';

  @override
  String get archiveAction => 'В архив';

  @override
  String get archiveRestore => 'Восстановить';

  @override
  String get archiveEmpty => 'В архиве ничего нет';

  @override
  String archivedOn(String day) {
    return 'В архиве с $day';
  }

  @override
  String get archivedAlready => 'В архиве';

  @override
  String get accountsArchived => 'Счета в архиве';

  @override
  String get accountsArchivedText =>
      'Они не участвуют в расчётах. Восстановленный счёт снова считается с последним остатком: введите тот, что на нём сейчас. Если для него читалось приложение банка, выберите для приложения счёт заново.';

  @override
  String accountRestoreEffect(String effect) {
    return 'Если восстановить: $effect';
  }

  @override
  String get accountRestoreBesides =>
      'Здесь учтены и блокировки на счёте, и ваши ответы, пока он был в архиве.';

  @override
  String get accountRestoreFirst => 'Сначала восстановите счёт';

  @override
  String get accountRestore => 'Восстановить счёт';

  @override
  String get accountRestored => 'Счёт снова в расчётах. Проверьте его остаток';

  @override
  String get paidArchived => 'Сначала восстановите счёт';

  @override
  String get paidArchivedText =>
      'Платёж оплачен со счёта, который сейчас в архиве. Пока счёт не восстановлен, платёж остаётся оплаченным.';

  @override
  String accountArchiveNamed(String name) {
    return 'Убрать в архив $name';
  }

  @override
  String get accountArchiveTitle => 'Убрать счёт в архив?';

  @override
  String get accountArchiveInstead => 'Убрать счёт в архив';

  @override
  String get accountArchiveBack => 'Вернуться к счёту';

  @override
  String get accountArchiveNotYet => 'Этот счёт пока нельзя убрать в архив';

  @override
  String get accountArchiveFirst =>
      'Сначала измените вот это: выберите другой счёт. Правила переводов можно и удалить, а копилки убрать в архив.';

  @override
  String get accountArchiveNoOther =>
      'Сначала измените вот это. Другого счёта такого типа нет: добавьте его. Правила переводов можно и удалить, а копилки убрать в архив.';

  @override
  String get accountUsePayment => 'обязательный платёж';

  @override
  String accountUseMoves(String day) {
    return 'переезжает с $day';
  }

  @override
  String get accountArchiveHolds =>
      'Блокировки на этом счёте больше не будут учитываться';

  @override
  String accountArchiveWithHolds(String effect) {
    return 'С учётом блокировок на этом счёте: $effect';
  }

  @override
  String accountArchiveBalance(String amount) {
    return 'Остаток $amount больше не будет учитываться';
  }

  @override
  String get accountArchiveLast =>
      'Другого повседневного счёта нет: «можно потратить» будет не из чего считать';

  @override
  String get accountArchiveHistory =>
      'История останется. То, что ждёт разбора, можно разобрать, но ответы учтутся, только когда счёт восстановлен.';

  @override
  String accountArchiveApps(String apps) {
    return 'Новые уведомления ($apps) будут ждать разбора, пока вы не выберете для них другой счёт.';
  }

  @override
  String get accountArchived => 'Счёт в архиве';

  @override
  String canSpendLower(String amount) {
    return '«Можно потратить» и прогноз станут меньше на $amount.';
  }

  @override
  String canSpendHigher(String amount) {
    return '«Можно потратить» и прогноз станут больше на $amount.';
  }

  @override
  String get canSpendSame => '«Можно потратить» не изменится.';

  @override
  String historyArchivedBalance(String amount) {
    return 'История остаётся. Последний остаток: $amount, он снова будет учитываться, если восстановить счёт.';
  }

  @override
  String get potsArchived => 'Копилки в архиве';

  @override
  String potsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count копилки',
      many: '$count копилок',
      few: '$count копилки',
      one: '$count копилка',
    );
    return '$_temp0';
  }

  @override
  String get potBackEmpty =>
      'Восстановленная копилка начинает с 0,00: деньги не вернутся. Взносы снова появятся в плане.';

  @override
  String potArchivedTo(String amount, String name) {
    return '$amount: переведены в «$name»';
  }

  @override
  String potArchivedReleased(String amount) {
    return '$amount: больше не отложены';
  }

  @override
  String get potRestored => 'Копилка снова в плане, в ней 0,00';

  @override
  String get potRestoredElsewhere =>
      'Другое устройство уже восстановило эту копилку. Счёт указан на её странице';

  @override
  String potRestoredOn(String account) {
    return 'Копилка снова в плане, на счёте «$account»';
  }

  @override
  String get potRestoreTitle => 'Восстановить копилку?';

  @override
  String get potRestoreAccount =>
      'Счёт, на котором она была, больше не используется. Выберите, где копить теперь.';

  @override
  String potMoved(String from, String to) {
    return 'Перенос накопленного: из «$from» в «$to»';
  }

  @override
  String get potReleased => 'Больше не отложено';

  @override
  String potMoveAmount(String amount) {
    return 'В ней $amount';
  }

  @override
  String get potMoveWhere => 'Куда деть деньги?';

  @override
  String get potMoveRelease => 'Не откладывать';

  @override
  String get potMoveReleaseText =>
      'Деньги останутся на накопительном счёте, но больше ни на что не отложены. «Можно потратить» не изменится.';

  @override
  String potMoveBank(String from, String to) {
    return 'Сами деньги пока на счёте «$from». Переведите их на «$to» в банке.';
  }

  @override
  String get potMoveMissing => 'Выберите, куда деть деньги.';

  @override
  String get potCloseLaterEmpty =>
      'Позже её можно восстановить, но начнёт она с 0,00: деньги не вернутся.';

  @override
  String get potCloseGoneText => 'Деньги второй раз не переносились.';

  @override
  String get potDeleteFinal =>
      'Вернуть её нельзя. Удаление можно только отменить в истории плана, пока не начался следующий период, и деньги не вернутся. Если копилка может ещё понадобиться, лучше уберите её в архив.';

  @override
  String get potDeleteRules => 'Правила перевода в неё перестанут действовать.';

  @override
  String get potDeleteClosed =>
      'В закрытых периодах копилка останется. Её операции останутся в истории счёта, но отменить, изменить или удалить их уже не получится.';

  @override
  String get cushionStays =>
      'Подушку нельзя удалить, если в неё уже приходили деньги или из неё брали.';

  @override
  String get dataTitle => 'Данные и учётная запись';

  @override
  String get dataYours => 'Ваши данные';

  @override
  String get dataExportText =>
      'Один файл JSON, в котором всё: счета, операции, план и его история. Он открывается без приложения. Текстов уведомлений в нём нет: они только на телефоне. Записей, которые ещё не отправлены на сервер, в нём тоже нет.';

  @override
  String get dataExportRunning => 'Собираем данные';

  @override
  String get dataExportRunningText =>
      'Файл сохранится на этом устройстве. Не уходите с этого экрана, иначе файла не будет.';

  @override
  String get dataExportCancel => 'Отменить';

  @override
  String get dataDelete => 'Удалить учётную запись';

  @override
  String get dataDeleteTitle => 'Удалить учётную запись?';

  @override
  String get dataDeleteForGood => 'Отменить это нельзя';

  @override
  String get dataDeleteText =>
      'С сервера удалится всё: счета, операции, план, накопления и их история. Общий учёт остаётся у совместных плательщиков, ваше имя в нём сменится на «удалённая учётная запись». Резервные копии сервера хранят данные ещё до 15 дней.';

  @override
  String get dataDeleteExport => 'Сначала сохранить данные';

  @override
  String get dataDeleteWrong => 'Неверный пароль. Учётная запись не удалена.';

  @override
  String get dataDeleteUnconfirmed =>
      'Возможно, учётная запись уже удалена. Проверьте соединение и повторите: если это так, вы выйдете из приложения на этом устройстве.';

  @override
  String get dataDeleteDevices =>
      'На всех ваших устройствах вы выйдете из приложения, и данные с них удалятся, как только появится связь. Записи, которые ещё не отправлены, пропадут. Если какое-то устройство уже показывает экран входа, данные на нём останутся. Чтобы удалить и их, войдите на нём до удаления учётной записи.';

  @override
  String get dataEntryText => 'Сохранить в файл, выйти, удалить';

  @override
  String get dataExportBusy =>
      'Он готовит другой файл. Повторите через минуту.';

  @override
  String get dataExportInBrowser => 'Файл передан браузеру, проверьте загрузки';

  @override
  String dataExportUnsent(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'В файле не будет $count неотправленной записи',
      many: 'В файле не будет $count неотправленных записей',
      few: 'В файле не будет $count неотправленных записей',
      one: 'В файле не будет $count неотправленной записи',
    );
    return '$_temp0';
  }

  @override
  String get dataDeleted => 'Учётная запись удалена';

  @override
  String get dataDeletedText => 'Копии на сервере хранятся ещё до 15 дней.';

  @override
  String get serverTooOld => 'Сервер этого ещё не умеет';

  @override
  String get serverTooOldText =>
      'Сначала нужно обновить сервер. Ничего не изменилось.';

  @override
  String get debts => 'Долги';

  @override
  String get debtsText => 'С людьми вне приложения';

  @override
  String get debtsEmpty => 'Долгов пока нет';

  @override
  String get debtsEmptyText =>
      'Добавьте человека, потом запишите, кто кому дал в долг.';

  @override
  String get debtsAddPerson => 'Добавить человека';

  @override
  String get debtsToMe => 'Вам должны';

  @override
  String get debtsByMe => 'Вы должны';

  @override
  String debtsToMeSum(String amount) {
    return 'вам должны $amount';
  }

  @override
  String debtsByMeSum(String amount) {
    return 'вы должны $amount';
  }

  @override
  String get debtsClosed => 'Закрытые';

  @override
  String get debtsClosedText => 'Здесь никто никому не должен.';

  @override
  String debtsPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count человека',
      many: '$count человек',
      few: '$count человека',
      one: '$count человек',
    );
    return '$_temp0';
  }

  @override
  String get debtsNoRecords => 'Записей пока нет';

  @override
  String get debtsRecord => 'Записать долг';

  @override
  String debtExpectedBy(String day) {
    return 'вернут до $day';
  }

  @override
  String debtGiveBackBy(String day) {
    return 'вернуть до $day';
  }

  @override
  String debtOverdueSince(String day) {
    return 'просрочено с $day';
  }

  @override
  String get debtNoDate => 'без срока';

  @override
  String debtPartOf(String amount, String when) {
    return '$amount $when';
  }

  @override
  String get debtOwesMe => 'Долг вам';

  @override
  String get debtIOwe => 'Ваш долг';

  @override
  String get debtSettled => 'Долгов нет';

  @override
  String debtClosedOn(String day) {
    return 'Закрыто $day';
  }

  @override
  String get debtInForecast => 'Учтено в прогнозе, но не в «можно потратить».';

  @override
  String get debtOutOfForecast =>
      'Возврата нет в прогнозе, пока вы не зададите новый срок.';

  @override
  String get debtInCanSpend => 'Вычтено из «можно потратить».';

  @override
  String get debtNotYetInCanSpend =>
      'Учтено в прогнозе, но в «можно потратить» ещё нет.';

  @override
  String get debtNotInForecast => 'В прогнозе этого нет, пока не задан срок.';

  @override
  String get debtSetNewDate => 'Задать новый срок';

  @override
  String get debtSetDate => 'Задать срок';

  @override
  String get debtChangeDate => 'Изменить срок';

  @override
  String get debtLent => 'Вы дали в долг';

  @override
  String get debtBorrowed => 'Вы взяли в долг';

  @override
  String get debtReturnedToMe => 'Вам вернули';

  @override
  String get debtReturnedByMe => 'Вы вернули';

  @override
  String get debtRecordRepayment => 'Записать возврат';

  @override
  String get debtRecordMore => 'Новый долг';

  @override
  String get debtRecordAgain => 'Новый долг';

  @override
  String get debtNew => 'Новая запись';

  @override
  String get debtRepayment => 'Возврат';

  @override
  String get debtEdit => 'Изменить запись';

  @override
  String debtEditNamed(String record) {
    return 'Изменить, $record';
  }

  @override
  String get debtWhat => 'Что произошло';

  @override
  String get debtWho => 'С кем';

  @override
  String get debtWhoMissing => 'Выберите, с кем.';

  @override
  String get debtSomeoneNew => 'Новый человек';

  @override
  String get debtBackToMe => 'Когда вернут, если известно';

  @override
  String get debtBackByMe => 'Когда вернуть, если известно';

  @override
  String get debtRemoveDate => 'Убрать срок';

  @override
  String get debtToAccount => 'На счёт';

  @override
  String get debtFromAccount => 'Со счёта';

  @override
  String get debtNoAccount => 'Без счёта';

  @override
  String get debtNoAccountNote =>
      'Наличные или до приложения: остатки не меняются';

  @override
  String get debtRecordAction => 'Записать';

  @override
  String debtRecordAmount(String amount) {
    return 'Записать $amount';
  }

  @override
  String get debtFuture => 'Этот день ещё не наступил.';

  @override
  String get debtFutureMissing => 'Выберите сегодня или день раньше.';

  @override
  String debtOpposite(String amount) {
    return 'Разница $amount станет долгом в обратную сторону';
  }

  @override
  String debtOppositeByMe(String name, String amount) {
    return 'После этого ваш долг ($name) составит $amount.';
  }

  @override
  String debtOppositeToMe(String name, String amount) {
    return 'После этого долг вам ($name) составит $amount.';
  }

  @override
  String debtNamedToMe(String name) {
    return '$name: долг вам';
  }

  @override
  String debtNamedByMe(String name) {
    return '$name: ваш долг';
  }

  @override
  String debtOwesAmount(String who, String amount) {
    return '$who: $amount';
  }

  @override
  String get debtSaved => 'Записано';

  @override
  String get debtLeaveWarning => 'Возможно, запись уже сохранена';

  @override
  String get debtLeaveWarningText => 'Проверьте долги, когда появится связь.';

  @override
  String get debtPersonGone => 'Этот человек удалён или в архиве.';

  @override
  String get debtOfTransaction => 'Долг или возврат';

  @override
  String get debtOfTransactionNote => 'Дано, взято в долг или возвращено';

  @override
  String get debtCorrect => 'Исправить сумму, дату или счёт';

  @override
  String get debtInArchive =>
      'Счёт этой операции в архиве: чтобы удалить запись или изменить назначение, восстановите счёт';

  @override
  String get debtModuleOff =>
      'Модуль «Долги» выключен: чтобы изменить, что это было, включите его в настройках';

  @override
  String get debtOffDeleted => 'Долг по ней в модуле «Долги» тоже удалится.';

  @override
  String get debtOffFollows => 'Сумма долга в модуле «Долги» тоже изменится.';

  @override
  String get debtOffStaysApart =>
      'Долг по второй операции останется в модуле «Долги», но уже без неё.';

  @override
  String get debtRefused => 'Не получилось сохранить долг';

  @override
  String get debtRefusedText =>
      'Человек, счёт или операция с тех пор изменились. Вернитесь и посмотрите снова.';

  @override
  String get debtDelete => 'Удалить запись';

  @override
  String get debtDeleteTitle => 'Удалить запись?';

  @override
  String get debtDeleteReview => 'Операция останется и будет ждать в разборе.';

  @override
  String get debtDeleteEveryday => 'Операция останется как повседневная трата.';

  @override
  String get debtDeleteIncome => 'Операция останется как обычное поступление.';

  @override
  String get debtDeleteCash =>
      'Она не связана с операцией: остатки не меняются.';

  @override
  String get debtDeleted => 'Запись удалена';

  @override
  String get personAddTitle => 'Кто это?';

  @override
  String get personName => 'Имя или прозвище';

  @override
  String get personNameHint => 'Видите только вы.';

  @override
  String get personNameMissing => 'Введите имя.';

  @override
  String get personAdd => 'Добавить';

  @override
  String get personUnconfirmed =>
      'Возможно, человек уже добавлен. Повторите, чтобы узнать: дважды он не добавится.';

  @override
  String get personLeaveWarning => 'Возможно, человек уже добавлен';

  @override
  String get personRename => 'Изменить имя';

  @override
  String get personArchiveTitle => 'Убрать человека в архив?';

  @override
  String personArchiveBalance(String amount) {
    return 'Долг $amount больше не будет учитываться';
  }

  @override
  String get personArchiveToMe => 'Его не будет в списке, суммах и прогнозе.';

  @override
  String get personArchiveByMe =>
      'Его не будет в списке, суммах, «можно потратить» и прогнозе.';

  @override
  String get personArchiveText =>
      'Записи останутся. Человека можно восстановить позже.';

  @override
  String get personArchived => 'Человек в архиве';

  @override
  String get personArchivedText =>
      'Долг не входит в расчёты. Восстановите человека, чтобы что-то записать или изменить.';

  @override
  String get personRestored => 'Человек восстановлен';

  @override
  String get personOnlyArchive =>
      'Человека с записями можно только убрать в архив: история сохранится.';

  @override
  String get personDeleteTitle => 'Удалить человека?';

  @override
  String get personDeleteText => 'Записей о долгах с этим человеком нет.';

  @override
  String get personHasRecords => 'Есть записи о долгах';

  @override
  String get personHasRecordsText =>
      'История пропала бы. Уберите человека в архив.';

  @override
  String get personDeleted => 'Человек удалён';

  @override
  String get personGone => 'Этого человека здесь больше нет';

  @override
  String get peopleArchived => 'Люди в архиве';

  @override
  String get peopleArchivedText =>
      'Их долги не входят в расчёты. Долги восстановленного человека снова учитываются.';

  @override
  String get transactionDebt => 'долг или возврат';

  @override
  String get cancelledDebt => 'Запись о долге удалена.';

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
    return '$name в архиве: чтобы изменить этот долг, восстановите человека';
  }

  @override
  String debtPersonArchived(String name) {
    return '$name теперь в архиве';
  }

  @override
  String get debtPersonArchivedText =>
      'Пока человек в архиве, записать ничего нельзя.';

  @override
  String debtPersonDeleted(String name) {
    return '$name: этого человека здесь больше нет';
  }

  @override
  String get debtPersonDeletedText =>
      'Человека удалили. Записать здесь ничего нельзя.';

  @override
  String get debtOtherAnswer => 'Если это было другое';

  @override
  String debtNamedAmount(String named, String amount) {
    return '$named $amount';
  }

  @override
  String debtUndoDeletes(String name) {
    return 'Долг: $name. «Отменить» удалит запись.';
  }

  @override
  String debtStays(String kind, String name) {
    return 'Запись «$kind» ($name) останется.';
  }

  @override
  String debtStaysApart(String kind, String name) {
    return 'Запись «$kind» ($name) останется, без операции.';
  }

  @override
  String get personRestoreFirst => 'Сначала восстановите человека';

  @override
  String debtEitherInArchive(String name) {
    return 'В архиве теперь счёт этой операции или $name';
  }

  @override
  String get effectDebtGone => 'Запись о долге удалится.';

  @override
  String get breakdownDebts => 'Ваши долги';

  @override
  String payoutDebtToMe(String name, String day) {
    return '$name: возврат вам, $day';
  }

  @override
  String payoutDebtByMe(String name, String day) {
    return '$name: ваш возврат, $day';
  }

  @override
  String get modules => 'Модули';

  @override
  String get modulesDebtsText => 'Кто кому должен, с людьми вне приложения';

  @override
  String get modulesOffText =>
      'Выключенный модуль скрывает свои данные, но не удаляет их. Долги при этом не входят в «можно потратить» и прогноз. Вторая валюта в них не входит, даже когда включена.';

  @override
  String moduleOff(String module) {
    return 'Модуль «$module» выключен';
  }

  @override
  String get moduleOffText =>
      'Его выключили на другом устройстве. Данные не удалены: чтобы продолжить, включите его в настройках.';

  @override
  String get setupModules => 'Добавьте то, что нужно';

  @override
  String get setupModulesText => 'Включить можно и позже, в настройках.';

  @override
  String get secondCurrency => 'Вторая валюта';

  @override
  String get secondCurrencyMissing => 'Выберите вторую валюту.';

  @override
  String get secondCurrencyRefused =>
      'Во второй валюте есть счёт или общий учёт, поэтому она остаётся прежней.';

  @override
  String get secondCurrencyLocked => 'Её не изменить: в ней уже есть счёт.';

  @override
  String get secondCurrencyHint =>
      'Счета в ней ведутся отдельно и не пересчитываются. После первого счёта в ней её не изменить.';

  @override
  String get secondCurrencyFixed => 'В этой валюте есть счёт';

  @override
  String secondCurrencyLedger(String login) {
    return 'В этой валюте учёт с $login. Чтобы её сменить, разорвите связь.';
  }

  @override
  String get secondThreshold => 'Крупная трата во второй валюте';

  @override
  String get modulesSecondCurrencyText => 'Отдельные счета и обмен';

  @override
  String get moduleOffRefusal => 'Этот модуль выключен';

  @override
  String get exchange => 'Обмен';

  @override
  String get exchangeEdit => 'Изменить обмен';

  @override
  String get exchangeGave => 'Отдано';

  @override
  String get exchangeReceived => 'Получено';

  @override
  String get exchangeIsInto => 'Во вторую валюту';

  @override
  String get exchangeIsFrom => 'Из второй валюты';

  @override
  String get exchangeReceivedOn => 'На какой счёт пришло';

  @override
  String get exchangeAmountReceived => 'Сколько пришло';

  @override
  String get exchangeGivenFrom => 'С какого счёта ушло';

  @override
  String get exchangeAmountGiven => 'Сколько ушло';

  @override
  String get exchangeNotRecorded => 'Ещё не записана';

  @override
  String get exchangeRate => 'Курс';

  @override
  String get exchangeInto => 'Обмен во вторую валюту';

  @override
  String get exchangeFrom => 'Обмен из второй валюты';

  @override
  String get exchangeNeither => 'Это не траты и не доход.';

  @override
  String exchangeLineInto(String amount) {
    return 'Обмен во вторую валюту: $amount';
  }

  @override
  String exchangeLineFrom(String amount) {
    return 'Обмен из второй валюты: $amount';
  }

  @override
  String get exchangeLineIntoText =>
      'Отдельная строка периода, а не повседневная трата.';

  @override
  String get exchangeLineFromText => 'Отдельная строка периода, а не доход.';

  @override
  String get exchangeBothAmounts => 'Нужны обе настоящие суммы.';

  @override
  String get exchangeCheck =>
      'Проверьте обе суммы: курс считается из них заново.';

  @override
  String get exchangeSave => 'Сохранить обмен';

  @override
  String get exchangeSaveBoth => 'Обе суммы верны, сохранить';

  @override
  String get exchangeSaved => 'Обмен сохранён';

  @override
  String get exchangeNoAccount => 'Для обмена нужен счёт в каждой валюте';

  @override
  String get exchangeNoSecondAccount =>
      'Сначала добавьте счёт во второй валюте.';

  @override
  String get exchangeNoMainAccount =>
      'Сначала добавьте счёт в основной валюте.';

  @override
  String get exchangeGone => 'Этого обмена больше нет';

  @override
  String get exchangeGoneText =>
      'Его удалили, или одна из его операций теперь что-то другое.';

  @override
  String get exchangeRefused => 'Обмен не сохранён';

  @override
  String get exchangeRefusedText =>
      'С тех пор изменился счёт или операция. Вернитесь и посмотрите ещё раз.';

  @override
  String get exchangeLeaveWarning => 'Возможно, обмен уже сохранён';

  @override
  String get exchangeSideWaits => 'Одна сторона, возможно, записана дважды';

  @override
  String get exchangeSideWaitsText => 'Сначала решите это в разборе.';

  @override
  String get accountCurrency => 'Валюта';

  @override
  String accountCurrencyMain(String code) {
    return 'Основная: $code';
  }

  @override
  String accountCurrencySecond(String code) {
    return 'Вторая: $code';
  }

  @override
  String get transactionExchange => 'обмен';

  @override
  String get transactionShared => 'общий расход';

  @override
  String get transactionSettlement => 'взаиморасчёт';

  @override
  String get sharesMismatch => 'Доли не складываются в сумму';

  @override
  String get pairBroken => 'Связь с совместным плательщиком разорвана';

  @override
  String get pairBrokenText => 'Общий учёт можно только смотреть.';

  @override
  String exchangeTo(String account) {
    return 'Обмен на счёт «$account»';
  }

  @override
  String exchangeFromAccount(String account) {
    return 'Обмен со счёта «$account»';
  }

  @override
  String get exchangeModuleOff =>
      'Модуль «Вторая валюта» выключен: чтобы изменить этот обмен, включите его в настройках';

  @override
  String get exchangeInArchive =>
      'Один из счетов в архиве: чтобы изменить, что это было, восстановите его';

  @override
  String get exchangeDeleteTitle => 'Удалить обмен?';

  @override
  String get exchangeUndoText =>
      'Обмен разделится, обе операции останутся. Вторая будет ждать в разборе, и эта тоже, если она крупная или решалась там.';

  @override
  String get cancelledExchange =>
      'Обмен разделён, вторая его операция ждёт в разборе.';

  @override
  String get exchangeRateChanged => 'Курс изменён';

  @override
  String get exchangeOtherAnswerText =>
      'Тогда обмен разделится, а вторая его операция будет ждать в разборе.';

  @override
  String get feedSecondNote =>
      'Остатки этих счетов не входят в прогноз и в «можно потратить»: они в другой валюте, по курсу не пересчитываются.';

  @override
  String exchangeLastOn(String day) {
    return 'последний $day';
  }

  @override
  String get accountSecondNote => 'во второй валюте';

  @override
  String get entryBetweenCurrencies =>
      'Между валютами это обмен: откройте «Ещё», затем «Обмен».';

  @override
  String get sourceAccountHidden =>
      'Счёт этого приложения во второй валюте, а её модуль выключен. Уведомления всё равно записываются.';

  @override
  String get duplicateExchangeApart =>
      'Тогда обмен из второй записи разделится, а другая его операция будет ждать в разборе.';

  @override
  String rateUnit(String many, String one) {
    return '$many за 1 $one';
  }

  @override
  String get staleHoldExchange =>
      'Это одна сторона обмена. Если банк её отменил, обмен отменится, а вторая операция попадёт в «Разбор».';

  @override
  String get staleHoldExchangeOff =>
      'Это одна сторона обмена. Если банк её отменил, сначала включите модуль «Вторая валюта» в настройках.';

  @override
  String get feedNoMainAccount => 'Добавьте счёт в основной валюте';

  @override
  String get feedNoMainAccountText =>
      '«Можно потратить» и прогноз считаются только в основной валюте.';

  @override
  String get exchangeUndoSplits =>
      '«Отменить» разделит обмен: обе операции останутся и будут ждать в разборе.';

  @override
  String get exchangeSideTaken => 'У второй стороны уже другое назначение';

  @override
  String get exchangeSideTakenText =>
      'Это указали на другом устройстве. Выберите другую операцию или «Ещё не записана».';

  @override
  String get exchangeSideTakenAlone =>
      'Это указали на другом устройстве. Если нужной операции здесь ещё нет, выберите «Ещё не записана».';

  @override
  String get exchangeSideMissing =>
      'Выберите вторую сторону или «Ещё не записана».';

  @override
  String get sharedExpenses => 'Общие расходы';

  @override
  String get modulesSharedText => 'Общий учёт с другим человеком';

  @override
  String get pairsText => 'Совместные плательщики на вашем сервере';

  @override
  String get pairsEmpty => 'Совместных плательщиков пока нет';

  @override
  String get pairsEmptyText =>
      'Вы оба пользуетесь приложением на одном сервере. Другому виден только общий учёт.';

  @override
  String get pairsInvite => 'Пригласить';

  @override
  String get pairsInviteLogin => 'Логин другого человека';

  @override
  String get pairsInviteHint =>
      'На том же сервере. Большие и маленькие буквы в логине различаются. Чтобы ответить, другой человек включит «Общие расходы» в своих настройках.';

  @override
  String get pairsInviteSend => 'Отправить приглашение';

  @override
  String get pairsInviteSent => 'Приглашение отправлено';

  @override
  String get pairsUserNotFound => 'Пользователь не найден';

  @override
  String get pairsSelf => 'Это ваш собственный логин';

  @override
  String pairsLinked(String login) {
    return 'Вы уже ведёте общие расходы с $login';
  }

  @override
  String pairsAlreadyInvited(String login) {
    return '$login уже приглашает вас: вернитесь и ответьте на приглашение';
  }

  @override
  String pairsOtherCurrency(String currency) {
    return 'У этого человека нет $currency в приложении. Попросите добавить эту валюту.';
  }

  @override
  String pairsOtherCurrencyChoice(String currency) {
    return 'У этого человека нет $currency в приложении. Выберите другую валюту или попросите добавить эту.';
  }

  @override
  String pairsOwnCurrency(String currency, String login) {
    return 'У вас нет $currency, а это валюта общего учёта с $login';
  }

  @override
  String get pairsCurrency => 'Валюта учёта';

  @override
  String pairsLedgerIn(String currency) {
    return 'Учёт будет в $currency';
  }

  @override
  String get pairsCurrencyFinal => 'Потом её не изменить.';

  @override
  String get pairsSecond =>
      'Это ваша вторая валюта: этот учёт не войдёт в повседневные траты, прогноз и «можно потратить».';

  @override
  String get pairsAcceptOff => 'Чтобы принять, включите модуль «Вторая валюта»';

  @override
  String pairsInviterCurrency(String login) {
    return '$login больше не может вести учёт в этой валюте. Приглашение можно отклонить.';
  }

  @override
  String get pairsChanged =>
      'Приглашение изменилось, посмотрите на него ещё раз';

  @override
  String get pairsReceived => 'приглашает вас вести общие расходы';

  @override
  String get pairsReceivedText =>
      'Другому человеку будет виден только общий учёт, больше ничего.';

  @override
  String get pairsAccept => 'Принять';

  @override
  String get pairsDecline => 'Отклонить';

  @override
  String pairsAccepted(String login) {
    return 'Теперь вы ведёте общие расходы с $login';
  }

  @override
  String get pairsDeclined =>
      'Приглашение отклонено. Если передумаете, пригласите этого человека сами.';

  @override
  String get pairsAnswered => 'Это приглашение больше не ждёт ответа';

  @override
  String get pairsActive => 'вы связаны';

  @override
  String get pairsBroken => 'связь разорвана';

  @override
  String get pairsDeletedAccount => 'Удалённая учётная запись';

  @override
  String pairsSentOn(String day) {
    return 'приглашение отправлено $day';
  }

  @override
  String get pairsDeclinedMark => 'отклонено';

  @override
  String get pairsInviteAgain => 'Пригласить снова';

  @override
  String pairsWaiting(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count приглашения ждут ответа',
      many: '$count приглашений ждут ответа',
      few: '$count приглашения ждут ответа',
      one: '$count приглашение ждёт ответа',
    );
    return '$_temp0';
  }

  @override
  String pairsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count совместного плательщика',
      many: '$count совместных плательщиков',
      few: '$count совместных плательщика',
      one: '$count совместный плательщик',
    );
    return '$_temp0';
  }

  @override
  String pairsAlreadyInvitedHere(String login) {
    return '$login уже приглашает вас: ответьте на приглашение в этом списке';
  }

  @override
  String get pairsOtherCurrencyText =>
      'Добавьте её второй валютой в настройках или отклоните приглашение.';

  @override
  String pairsAgainGone(String currency) {
    return 'У вас больше нет $currency в приложении.';
  }

  @override
  String get pairsInviteOther =>
      'Чтобы пригласить в другой валюте, нажмите «Пригласить» внизу.';

  @override
  String pairsSecondFixed(String currency) {
    return 'Ваша вторая валюта $currency, и её не изменить: в ней есть счёт или общий учёт. Приглашение можно отклонить.';
  }

  @override
  String pairsSentWaiting(String day) {
    return 'ждёт ответа, отправлено $day';
  }

  @override
  String get modulesOffShared =>
      'У совместных плательщиков общий учёт остаётся.';

  @override
  String pairsInvitesYou(String login) {
    return '$login приглашает вас';
  }

  @override
  String get pairsTurnOn => 'Включите, чтобы ответить';

  @override
  String get pairsAnswer => 'Ответить';

  @override
  String get pairsInvitationOff =>
      'Приглашение в общие расходы: включите модуль';

  @override
  String pairsInvitationsOff(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count приглашения',
      many: '$count приглашений',
      few: '$count приглашения',
      one: '$count приглашение',
    );
    return '$_temp0 в общие расходы: включите модуль';
  }

  @override
  String get ledgerText => 'Общий учёт';

  @override
  String get ledgerNotInCanSpend => 'Не входит в «можно потратить»';

  @override
  String get ledgerSecond =>
      'Не входит в повседневные траты, прогноз и «можно потратить».';

  @override
  String get ledgerHidden =>
      'Этот учёт во второй валюте: включите модуль, чтобы увидеть его';

  @override
  String get ledgerBalance => 'Баланс';

  @override
  String get ledgerEmpty => 'Общих расходов пока нет';

  @override
  String get ledgerEmptyText => 'Запишите первый: его увидите вы оба.';

  @override
  String get ledgerRecords => 'Записи';

  @override
  String get ledgerEarlier => 'Показать более ранние записи';

  @override
  String get ledgerRecordExpense => 'Записать расход';

  @override
  String get ledgerSettleUp => 'Рассчитаться';

  @override
  String get ledgerSharesAndLink => 'Доли и связь';

  @override
  String get ledgerYouPaid => 'Вы заплатили';

  @override
  String ledgerTheyPaid(String name) {
    return '$name: оплата';
  }

  @override
  String ledgerYouGave(String name) {
    return 'Вы отдали $name';
  }

  @override
  String ledgerTheyGave(String name) {
    return 'Вы получили от $name';
  }

  @override
  String ledgerDeletedTitle(String record) {
    return '$record, удалено';
  }

  @override
  String ledgerDeletedBy(String name, String when) {
    return '$name: удаление, $when';
  }

  @override
  String ledgerDeletedByYou(String when) {
    return 'Вы удалили, $when';
  }

  @override
  String ledgerChangedBy(String name, String when) {
    return '$name: изменение, $when';
  }

  @override
  String ledgerChangedByYou(String when) {
    return 'Вы изменили, $when';
  }

  @override
  String get ledgerSharedEqually => 'поровну';

  @override
  String ledgerSharedOwn(String share) {
    return 'ваша доля $share';
  }

  @override
  String ledgerBalanceBecame(String amount) {
    return 'Баланс стал $amount';
  }

  @override
  String ledgerWith(String name) {
    return 'Вместе с $name';
  }

  @override
  String ledgerSharedWith(String name) {
    return 'Общий расход с $name';
  }

  @override
  String ledgerOfIt(String owes) {
    return '$owes из этой суммы';
  }

  @override
  String get ledgerYourShare => 'Ваша доля';

  @override
  String ledgerShareOf(String name) {
    return '$name: доля';
  }

  @override
  String get ledgerYou => 'Вы';

  @override
  String get ledgerExpense => 'Общий расход';

  @override
  String get ledgerSettlement => 'Взаиморасчёт';

  @override
  String get ledgerWhatFor => 'За что, если хотите';

  @override
  String get ledgerWhatForLong => 'Этот текст слишком длинный.';

  @override
  String get ledgerWhoPaid => 'Кто заплатил';

  @override
  String get ledgerWhoGave => 'Кто отдал деньги';

  @override
  String get ledgerShares => 'Доли';

  @override
  String get ledgerEqual => 'Поровну';

  @override
  String get ledgerPercent => 'Проценты';

  @override
  String get ledgerAmounts => 'Суммы';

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
    return 'Доли — $shares, расход — $amount';
  }

  @override
  String ledgerShareOutMore(String amount) {
    return 'Распределите ещё $amount.';
  }

  @override
  String ledgerShareOutLess(String amount) {
    return 'Уменьшите доли на $amount.';
  }

  @override
  String get ledgerPercentMissing => 'Введите целый процент от 0 до 100.';

  @override
  String get ledgerSharesMissing => 'Введите обе доли.';

  @override
  String ledgerPartnerSees(String name) {
    return '$name увидит изменение';
  }

  @override
  String get ledgerHistoryKeeps =>
      'В истории останется, кто, что и когда изменил.';

  @override
  String ledgerWas(String amount) {
    return 'было $amount';
  }

  @override
  String ledgerTransactionStays(String amount) {
    return 'Ваша операция не изменится: $amount.';
  }

  @override
  String get ledgerPayerDetaches =>
      'Ваша операция больше не будет относиться к этой записи.';

  @override
  String get ledgerChangedMeanwhile =>
      'Запись изменили, пока она была открыта здесь';

  @override
  String get ledgerChangedMeanwhileText =>
      'Сохранится только то, что вы измените здесь. Остальное останется таким, как в учёте, а не как на этом экране.';

  @override
  String get ledgerRecordDeleted => 'Эта запись удалена';

  @override
  String get ledgerRecordDeletedText =>
      'Она остаётся в истории и не учитывается.';

  @override
  String get ledgerRecordGone => 'Этой записи здесь больше нет';

  @override
  String get ledgerGone => 'Этого учёта здесь больше нет';

  @override
  String get ledgerUsualShares => 'Обычные доли';

  @override
  String get ledgerUsualSharesNote =>
      'Для новых записей. Прежние не изменятся.';

  @override
  String get ledgerUsualSharesSaved => 'Обычные доли сохранены';

  @override
  String get ledgerBreak => 'Разорвать связь';

  @override
  String ledgerBreakTitle(String name) {
    return 'Разорвать связь с $name?';
  }

  @override
  String get ledgerBreakText =>
      'Новые записи станут невозможны. История и итоговый баланс останутся видны вам обоим.';

  @override
  String get ledgerBreakFinal =>
      'Отменить это нельзя: новое приглашение начнёт новый учёт.';

  @override
  String get ledgerBroken => 'Связь разорвана';

  @override
  String get ledgerBrokenText =>
      'История остаётся у вас обоих, новые записи невозможны.';

  @override
  String get ledgerAccountDeletedText =>
      'Эту учётную запись удалили. История остаётся у вас, новые записи невозможны.';

  @override
  String get ledgerReadOnly => 'Только просмотр';

  @override
  String get ledgerFinalBalance => 'Итоговый баланс';

  @override
  String get ledgerSettlementNote => 'Не доход и не расход';

  @override
  String get ledgerSettlementNoteText => 'Меняется только общий баланс.';

  @override
  String get ledgerRecordSettlement => 'Записать взаиморасчёт';

  @override
  String get ledgerYourTransaction => 'Ваша операция';

  @override
  String ledgerDeleteSeen(String name) {
    return '$name увидит в истории, что вы удалили запись.';
  }

  @override
  String get ledgerDeleteNoTransaction =>
      'Ваших операций по ней нет: ваши остатки не изменятся.';

  @override
  String get ledgerRefused => 'Не получилось сохранить запись';

  @override
  String get ledgerRefusedText =>
      'Запись, счёт или операция с тех пор изменились. Вернитесь и посмотрите снова.';

  @override
  String get ledgerLeaveText => 'Проверьте общий учёт, когда появится связь.';

  @override
  String get ledgerExpenseOption => 'Оплачено за вас обоих';

  @override
  String get ledgerSettlementOption => 'С совместным плательщиком';

  @override
  String get ledgerWithWhom => 'С кем';

  @override
  String get ledgerWhomMissing => 'Выберите совместного плательщика.';

  @override
  String get ledgerWhomGone =>
      'Связь с этим совместным плательщиком разорвана.';

  @override
  String get ledgerThere => 'Уже есть в учёте';

  @override
  String ledgerThereNote(String name, String when) {
    return '$name: запись, $when';
  }

  @override
  String get ledgerThereGone =>
      'Выберите снова: выбранная запись больше не подходит.';

  @override
  String ledgerDiffer(String transaction, String record) {
    return 'Суммы отличаются: ваша операция — $transaction, запись — $record';
  }

  @override
  String get ledgerDifferText => 'Обе останутся как есть.';

  @override
  String get ledgerLink => 'Связать с записью';

  @override
  String get ledgerEffectGone => 'Запись в общем учёте тоже удалится.';

  @override
  String get ledgerEffectStays => 'Запись в общем учёте останется как есть.';

  @override
  String get ledgerMayFollow =>
      'Запись в общем учёте меняется вместе с операцией, только если сделана из неё.';

  @override
  String ledgerEffectBelow(String name, String amount) {
    return '$name: доля $amount. Общий расход не может быть меньше: сначала измените доли в учёте.';
  }

  @override
  String get ledgerOffDeleted =>
      'Запись о ней в модуле «Общие расходы» тоже удалится.';

  @override
  String get ledgerOffFollows =>
      'Запись о ней в модуле «Общие расходы» тоже изменится.';

  @override
  String get ledgerModuleOff =>
      'Модуль «Общие расходы» выключен: чтобы изменить, что это было, включите его в настройках';

  @override
  String ledgerBrokenPurpose(String name) {
    return 'Связь с $name разорвана: изменить, что это было, нельзя';
  }

  @override
  String get ledgerCancelledGone => 'Запись в общем учёте удалена.';

  @override
  String get ledgerCancelledStays =>
      'Запись осталась в общем учёте, без этой операции.';

  @override
  String ledgerUndoDeletes(String name) {
    return 'Общий учёт с $name. «Отменить» удалит запись.';
  }

  @override
  String ledgerUndoKeeps(String name) {
    return 'Общий учёт с $name. «Отменить» оставит запись.';
  }

  @override
  String get ledgerStaleHold =>
      'Если банк её отменил, запись о ней в общем учёте тоже удалится.';

  @override
  String get ledgerStaleHoldStays =>
      'Если банк её отменил, запись в общем учёте останется как есть.';

  @override
  String get ledgerStaleHoldOff =>
      'Если банк её отменил, запись о ней в модуле «Общие расходы» тоже удалится.';

  @override
  String get ledgerStaysApart =>
      'Запись о второй останется в общем учёте, но уже без неё.';

  @override
  String get ledgerOneGoes =>
      'Обе есть в одном общем учёте: запись о второй удалится.';

  @override
  String get ledgerOwesYou => 'долг вам';

  @override
  String get ledgerYouOwe => 'ваш долг';

  @override
  String get ledgerSettled => 'долгов нет';

  @override
  String get ledgerSharesChanged => 'Доли изменены';

  @override
  String get ledgerPayerChanged => 'Изменено, кто заплатил';

  @override
  String get ledgerDayChanged => 'День изменён';

  @override
  String get ledgerWhatForChanged => 'Изменено, за что';

  @override
  String get ledgerNothingSaid => 'не указано';

  @override
  String get ledgerMade => 'Записано';

  @override
  String get ledgerWhoGaveMissing => 'Выберите, кто отдал деньги.';

  @override
  String get ledgerThereMissing => 'Выберите запись или «Новая запись».';

  @override
  String get ledgerNoTransaction => 'Вашей операции здесь нет';

  @override
  String get ledgerPartnerSeesNot => 'Операцию и счёт видите только вы.';

  @override
  String get ledgerUsualSharesNotSaved => 'Обычные доли не сохранены';

  @override
  String get ledgerUsualSharesNotSavedText => 'То, что вы выбрали, пропадёт.';

  @override
  String get ledgerDeletedPurpose =>
      'Учётная запись совместного плательщика удалена: изменить, что это было, нельзя';

  @override
  String get ledgerThereMore => 'Показать ещё';

  @override
  String get ledgerThereChoose => 'Выбрать запись из учёта';

  @override
  String ledgerNow(String values) {
    return 'Сейчас: $values';
  }

  @override
  String get ledgerNowNoWhatFor => 'без «За что»';

  @override
  String ledgerNoAccountShare(String name) {
    return 'Остатки не изменятся, повседневные траты уменьшатся на долю $name';
  }

  @override
  String ledgerNoAccountShareOf(String amount, String name) {
    return 'Остатки не изменятся, повседневные траты уменьшатся на $amount (доля $name)';
  }

  @override
  String get ledgerNoAccountGave =>
      'Остатки не изменятся, повседневные траты уменьшатся на эту сумму';

  @override
  String ledgerNoAccountGaveOf(String amount) {
    return 'Остатки не изменятся, повседневные траты уменьшатся на $amount';
  }

  @override
  String get ledgerNoAccountGot =>
      'Остатки не изменятся, повседневные траты увеличатся на эту сумму';

  @override
  String ledgerNoAccountGotOf(String amount) {
    return 'Остатки не изменятся, повседневные траты увеличатся на $amount';
  }

  @override
  String get ledgerFromOtherAccount => 'Со счёта в другой валюте';

  @override
  String get ledgerToOtherAccount => 'На счёт в другой валюте';

  @override
  String ledgerOtherNotLeft(String currency) {
    return 'Повседневные траты не изменятся: деньги ушли не с ваших счетов в $currency. Остаток того счёта не изменится: оплату запишите там отдельно.';
  }

  @override
  String ledgerOtherNotCome(String currency) {
    return 'Повседневные траты не изменятся: деньги пришли не на ваши счета в $currency. Остаток того счёта не изменится: поступление запишите там отдельно.';
  }

  @override
  String get ledgerOtherRecordPayment =>
      'Остаток того счёта не изменится: оплату запишите там отдельно.';

  @override
  String get ledgerOtherRecordMoney =>
      'Остаток того счёта не изменится: поступление запишите там отдельно.';

  @override
  String get ledgerOnlyYou => 'Это видите только вы.';

  @override
  String ledgerPartnerSeesExpense(String name) {
    return '$name увидит сумму, день, доли и «За что»';
  }

  @override
  String ledgerPartnerSeesSettlement(String name) {
    return '$name увидит сумму и день, а операцию и счёт — нет.';
  }

  @override
  String ledgerThereNoteOwn(String name, String when) {
    return 'Ваша запись вместе с $name, $when';
  }

  @override
  String ledgerLinkHow(String option) {
    return 'Если она есть, откройте её в «Разборе» или в истории, выберите «$option», а затем эту запись.';
  }

  @override
  String ledgerUndoneDeleted(String name) {
    return '$name: запись об этой операции удалена в общем учёте.';
  }

  @override
  String ledgerUndonePayer(String name) {
    return '$name: в записи об этой операции исправлено, кто заплатил.';
  }

  @override
  String ledgerEffectAmount(String amount, String name) {
    return 'Запись в общем учёте станет $amount, $name увидит изменение.';
  }

  @override
  String ledgerEffectDay(String day, String name) {
    return 'День записи в общем учёте станет другим: $day, $name увидит изменение.';
  }

  @override
  String ledgerEffectAmountDay(String amount, String day, String name) {
    return 'Запись в общем учёте станет $amount от $day, $name увидит изменение.';
  }

  @override
  String get scenarios => 'Сценарии';

  @override
  String get modulesScenariosText => 'Будущее с другим доходом или расходом';

  @override
  String get scenariosText => 'Сценарии не меняют план';

  @override
  String scenariosOn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сценария включены',
      many: '$count сценариев включены',
      few: '$count сценария включены',
      one: '$count сценарий включён',
    );
    return '$_temp0';
  }

  @override
  String get scenariosFull => 'Сценариев слишком много';

  @override
  String get scenariosFullText => 'Удалите один, чтобы добавить другой.';

  @override
  String get scenarioEmpty => 'Что будет, если работать меньше?';

  @override
  String scenarioEmptyExample(String income, String was, String date) {
    return 'Например, ожидаемый доход с $date не $was, а $income.';
  }

  @override
  String get scenarioEmptyText =>
      'Вы увидите это поверх прогноза, а план не изменится.';

  @override
  String get scenarioTry => 'Попробовать пример';

  @override
  String get scenarioExample => 'Меньше работы';

  @override
  String get scenarioNew => 'Новый сценарий';

  @override
  String get scenario => 'Сценарий';

  @override
  String scenarioLine(String what, String content, String date) {
    return '$what: $content, с $date';
  }

  @override
  String scenarioLineOnce(String what, String content, String date) {
    return '$what: $content, $date';
  }

  @override
  String scenarioLinesMore(int count) {
    return 'Ещё изменений: $count';
  }

  @override
  String scenarioFrom(String what, String date) {
    return '$what, с $date';
  }

  @override
  String scenarioShort(String name, String amount, String date) {
    return '$name: $date не хватит $amount';
  }

  @override
  String get scenarioShortUsual => 'Даже при обычном доходе.';

  @override
  String get scenarioShortCautious => 'При осторожном доходе.';

  @override
  String get scenarioOnlyShown => 'План и «можно потратить» не меняются.';

  @override
  String get scenarioShowFeed => 'Показать в ленте';

  @override
  String get scenarioShown => 'Показан в ленте';

  @override
  String scenarioShownOf(String name) {
    return 'Показан в ленте: «$name»';
  }

  @override
  String scenarioTooLarge(String name) {
    return '$name: суммы слишком большие, их не посчитать';
  }

  @override
  String get scenarioChanges => 'Изменения';

  @override
  String get scenarioAdd => 'Добавить изменение';

  @override
  String get scenarioAddIt => 'Добавить изменение';

  @override
  String get scenarioChangesMissing => 'Добавьте изменение.';

  @override
  String scenarioChangesFull(int count) {
    return 'В сценарии не больше $count изменений.';
  }

  @override
  String get scenarioDeleteChange => 'Удалить изменение';

  @override
  String get scenarioSaveShow => 'Сохранить и показать в ленте';

  @override
  String get scenarioSaved => 'Сценарий сохранён';

  @override
  String get scenarioLeaveWarning => 'Возможно, сценарий уже добавлен';

  @override
  String get scenarioGone => 'Этого сценария больше нет';

  @override
  String get scenarioGoneText =>
      'Его или что-то из него удалили на другом устройстве.';

  @override
  String get scenarioSaveFirst => 'Сначала сохраните изменения.';

  @override
  String get scenarioTurnOnFirst => 'Сначала включите сценарий.';

  @override
  String get scenarioChangesLost => 'Изменения не сохранятся';

  @override
  String get scenarioChangesLostText => 'Сценарий останется прежним.';

  @override
  String get scenarioNotAdded => 'Сценарий ещё не добавлен.';

  @override
  String get scenarioNotApplicable => 'неприменимо';

  @override
  String get scenarioItemGone => 'удалено из плана';

  @override
  String scenarioIgnored(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Не учитываются $count изменения',
      many: 'Не учитываются $count изменений',
      few: 'Не учитываются $count изменения',
      one: 'Не учитывается $count изменение',
    );
    return '$_temp0';
  }

  @override
  String scenarioIgnoredText(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'В ленте их нет, и в план они не попадут.',
      many: 'В ленте их нет, и в план они не попадут.',
      few: 'В ленте их нет, и в план они не попадут.',
      one: 'В ленте этого нет, и в план это не попадёт.',
    );
    return '$_temp0';
  }

  @override
  String get scenarioDelete => 'Удалить сценарий';

  @override
  String get scenarioDeleteTitle => 'Удалить сценарий?';

  @override
  String get scenarioDeleteText => 'План не изменится';

  @override
  String get scenarioDeleted => 'Сценарий удалён';

  @override
  String get scenarioKind => 'Что изменится?';

  @override
  String get scenarioIncomeText => 'Другая сумма, ставка или часы, или 0';

  @override
  String get scenarioNoIncome => 'Без дохода';

  @override
  String get scenarioExpense => 'Новый расход';

  @override
  String get scenarioExpenseText => 'Один раз или каждый период';

  @override
  String get scenarioContribution => 'Взнос';

  @override
  String get scenarioContributionText => 'В копилку или подушку';

  @override
  String get scenarioItem => 'Что-то в плане';

  @override
  String get scenarioItemText => 'Платёж, событие, повседневные траты';

  @override
  String scenarioInPlan(String amount) {
    return 'В плане $amount';
  }

  @override
  String get scenarioNoPots => 'В плане нет ни подушки, ни копилки без даты.';

  @override
  String get scenarioNoItems =>
      'В плане нет ни платежей, ни событий, ни повседневных трат.';

  @override
  String get scenarioWhat => 'Что';

  @override
  String get scenarioWhatMissing => 'Выберите, что изменится.';

  @override
  String get scenarioBecomes => 'Станет';

  @override
  String get scenarioZero => '0 — совсем без этого.';

  @override
  String get scenarioApply => 'Применить сценарий';

  @override
  String get scenarioApplyTitle => 'Применить сценарий?';

  @override
  String get scenarioApplyText => 'План изменится';

  @override
  String get scenarioApplyNothing => 'Применять нечего.';

  @override
  String get scenarioChanged => 'Сценарий изменился, проверьте список';

  @override
  String get scenarioCheckFirst => 'Сначала проверьте список.';

  @override
  String get scenarioChecked => 'Список верный';

  @override
  String scenarioClosed(String what) {
    return '«$what» начинается в закрытом периоде. Измените или удалите это в сценарии.';
  }

  @override
  String get scenarioOpenChange => 'Открыть изменение';

  @override
  String get scenarioClosedFirst => 'Сначала измените сценарий.';

  @override
  String get scenarioApplying => 'Применяем';

  @override
  String get scenarioApplied => 'План изменён, сценарий выключен';

  @override
  String get scenarioKeep => 'Оставить сценарием';

  @override
  String get scenarioIsOff => 'Сценарий выключен';

  @override
  String get scenarioIsOffText =>
      'Его применили или выключили на другом устройстве.';

  @override
  String get scenarioWith => 'со сценарием';

  @override
  String get scenarioTurnOff => 'Выключить';

  @override
  String scenarioTurnOffOf(String name) {
    return 'Выключить «$name»';
  }

  @override
  String scenarioChart(
    String name,
    String usual,
    String cautious,
    String date,
  ) {
    return '$name: на $date обычный $usual, осторожный $cautious.';
  }

  @override
  String get scenarioGoals => 'Цели со сценарием';

  @override
  String scenarioSame(String dates) {
    return 'без изменений: $dates';
  }
}
