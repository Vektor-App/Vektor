import 'package:flutter_test/flutter_test.dart';
import 'package:patrol/patrol.dart';

import '../../test/capture/notification_channel_contract.dart';
import 'support.dart';

const isFixed = bool.fromEnvironment('FIXED');

void main() {
  for (var i = 10; i < 28; i++) {
    patrolTest('pair $i a', ($) async {
      final phone = AndroidPhone();
      await phone.setAccess(isGranted: false);
      await ask('clear');
      await ask('keepInbox');
      if (isFixed) await ask('letPost');

      await notificationChannelContract['the silence config is taken']!(phone);
    });

    patrolTest('pair $i b', ($) async {
      final phone = AndroidPhone();
      await ask('clear');
      await ask('keepInbox');
      await phone.setAccess(isGranted: true);
      await phone.channel.setWatchedPackages([phone.package]);
      expect(await ask('isCapturing'), 'false');

      await phone.post('one', title: 'Bank', text: 'paid_30');
      await phone.settle();
      expect(await ask('isCapturing'), 'true');

      await phone.channel.setWatchedPackages([]);
      expect(await ask('isCapturing'), 'false');
    });
  }
}
