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
      'Они сделаны без соединения. Подключитесь к серверу, чтобы сначала отправить их.';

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
}
