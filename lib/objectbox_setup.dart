// lib/objectbox_setup.dart
import 'objectbox.g.dart';
import 'models.dart';
import 'package:objectbox/objectbox.dart';

late final Store store;
late final Box<Product> productBox;
SyncClient? syncClient;

Future<void> initObjectBox() async {
  store = await openStore();
  productBox = store.box<Product>();

  // Change to your environment:
  // Emulator -> 10.0.2.2, Genymotion -> 10.0.3.2, physical device -> PC LAN IP
  const syncServerIp = '172.17.210.167';
  const syncServerPort = 9999;
  final uri = 'ws://$syncServerIp:$syncServerPort';
  print('🔌 Connecting to sync server at: $uri');

  try {
    // create the single global client (only once)
    syncClient ??= Sync.client(
      store,
      uri,
      SyncCredentials.none(),
    );

    // Attach diagnostic listener (only once)
    syncClient!.connectionEvents.listen((event) {
      print('🔁 Sync connection event: $event');
    });

    // Start only if not already logged in (loggedIn means connected)
    final current = syncClient!.state();
    print('🔁 Current sync state before start(): $current');

    if (current != SyncState.loggedIn) {
      try {
        syncClient!.start();
        print('✅ Sync client started');
      } catch (e) {
        print('❌ Sync client start error: $e');
      }
    } else {
      print('ℹ️ Sync already logged in: $current');
    }

    // optional: simple periodic diagnostic log
    Stream.periodic(const Duration(seconds: 3)).listen((_) {
      try {
        print('🔍 Sync state (diag): ${syncClient?.state()}');
      } catch (_) {}
    });
  } catch (e, st) {
    print('❌ initObjectBox error: $e\n$st');
  }
}
