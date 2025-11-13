// lib/screens/sync_screen.dart
import 'dart:async';
import 'package:flutter/material.dart';
import '../objectbox_setup.dart';
import 'package:objectbox/objectbox.dart';

class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key});

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  SyncConnectionEvent? connectionEvent;
  StreamSubscription<SyncConnectionEvent>? connectionSub;

  @override
  void initState() {
    super.initState();
    _setupListenerWithRetry();
  }

  void _setupListenerWithRetry([int retries = 0]) {
    if (syncClient == null) {
      if (retries < 5) {
        Future.delayed(const Duration(milliseconds: 300), () => _setupListenerWithRetry(retries + 1));
      } else {
        print('⚠️ syncClient still null after retries');
      }
      return;
    }

    connectionSub?.cancel();
    connectionSub = syncClient!.connectionEvents.listen((evt) {
      if (!mounted) return;
      setState(() {
        connectionEvent = evt;
      });
      print('🔁 (UI) Sync connection event: $evt');
    }, onError: (e) {
      print('❌ connectionEvents stream error: $e');
    });
  }

  @override
  void dispose() {
    connectionSub?.cancel();
    super.dispose();
  }

  bool get _connected {
    // Use loggedIn as indicator of a working connection
    final byEvent = connectionEvent == SyncConnectionEvent.connected;
    final byState = syncClient != null && syncClient!.state() == SyncState.loggedIn;
    return byEvent || byState;
  }

  void _restartSync() {
    if (syncClient == null) {
      print('⚠️ cannot restart, syncClient is null');
      return;
    }
    try {
      final s = syncClient!.state();
      if (s == SyncState.loggedIn) {
        print('ℹ️ already connected: $s');
        return;
      }
      syncClient!.start();
      print('🔄 requested syncClient.start()');
    } catch (e) {
      print('❌ Restart failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final connected = _connected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sync Status'),
        backgroundColor: Colors.orange,
        centerTitle: true,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              children: [
                Icon(Icons.circle, color: connected ? Colors.green : Colors.red, size: 12),
                const SizedBox(width: 6),
                Text(connected ? 'Online' : 'Offline'),
              ],
            ),
          ),
        ],
      ),
      body: Center(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.sync, size: 80, color: connected ? Colors.green : Colors.orangeAccent),
          const SizedBox(height: 12),
          Text(
            connected ? 'Connected to Sync Server' : 'Connecting to Sync Server...',
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('Restart Sync'),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
            onPressed: _restartSync,
          ),
        ]),
      ),
    );
  }
}
