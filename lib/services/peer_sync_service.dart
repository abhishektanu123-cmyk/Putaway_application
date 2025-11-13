import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:multicast_dns/multicast_dns.dart';
import '../models.dart';
import '../objectbox.g.dart';
import '../objectbox_setup.dart';

/// 🔄 PeerSyncService — Real-time bidirectional local Wi-Fi sync for ObjectBox
/// - Auto-discovers peers on same network
/// - Keeps persistent socket connection
/// - Live-updates peers when local DB changes
class PeerSyncService {
  static final PeerSyncService _instance = PeerSyncService._internal();
  factory PeerSyncService() => _instance;
  PeerSyncService._internal();

  final int port = 4040;

  String? localIp;
  ServerSocket? _server;
  Socket? _clientSocket;
  final List<Socket> _clients = [];
  final List<String> _foundPeers = [];

  bool isRunning = false;
  bool isConnected = false;

  final MDnsClient _mdns = MDnsClient();
  final StreamController<List<String>> _peersStreamController =
  StreamController<List<String>>.broadcast();
  final StreamController<void> _dbWatcher = StreamController.broadcast();

  Stream<List<String>> get discoveredPeersStream =>
      _peersStreamController.stream;

  Timer? _autoSyncTimer;

  /// Start the sync service
  Future<void> start(void Function(String) onStatus) async {
    if (isRunning) return;

    final connection = await Connectivity().checkConnectivity();
    if (connection == ConnectivityResult.none) {
      onStatus("⚠️ Not connected to Wi-Fi");
      return;
    }

    try {
      // find local IP
      final interfaces = await NetworkInterface.list(
        includeLoopback: false,
        type: InternetAddressType.IPv4,
      );
      localIp = interfaces.first.addresses.first.address;
      onStatus("📶 Local IP: $localIp");

      // start server
      _server = await ServerSocket.bind(localIp, port);
      _server!.listen(_handleClient);
      onStatus("✅ Server started on $localIp:$port");

      // start mdns
      await _mdns.start();
      _discoverPeers(onStatus);

      // watch DB for changes
      _dbWatcher.stream.listen((_) => broadcastData(onStatus));

      // auto sync every 10 seconds for safety
      _autoSyncTimer =
          Timer.periodic(const Duration(seconds: 10), (_) => broadcastData(onStatus));

      isRunning = true;
      onStatus("🚀 Peer sync active");
    } catch (e) {
      onStatus("❌ Failed to start: $e");
    }
  }

  /// Handle incoming client connections
  void _handleClient(Socket client) {
    _clients.add(client);
    isConnected = true;
    client.listen(
          (data) => _onDataReceived(utf8.decode(data)),
      onError: (e) => print("⚠️ Client error: $e"),
      onDone: () {
        _clients.remove(client);
        if (_clients.isEmpty) isConnected = false;
      },
    );
  }

  /// Discover other peers on LAN
  void _discoverPeers(void Function(String) onStatus) {
    _mdns.lookup<PtrResourceRecord>(
      ResourceRecordQuery.serverPointer('_ezinventory._tcp.local'),
    ).listen((PtrResourceRecord record) async {
      try {
        final srv = await _mdns.lookup<SrvResourceRecord>(
          ResourceRecordQuery.service(record.domainName),
        ).first;

        final ip = await _mdns.lookup<IPAddressResourceRecord>(
          ResourceRecordQuery.addressIPv4(record.domainName),
        ).first;

        final peerIp = ip.address.address;
        if (!_foundPeers.contains(peerIp) && peerIp != localIp) {
          _foundPeers.add(peerIp);
          _peersStreamController.add(List.from(_foundPeers));
          onStatus("🔍 Found peer: $peerIp:${srv.port}");
        }
      } catch (e) {
        onStatus("⚠️ Discovery error: $e");
      }
    });
  }

  /// Connect to peer manually
  Future<void> connectToPeer(String ip, void Function(String) onStatus) async {
    try {
      _clientSocket = await Socket.connect(ip, port, timeout: const Duration(seconds: 5));
      isConnected = true;
      onStatus("🔗 Connected to $ip");

      _clientSocket!.listen(
            (data) => _onDataReceived(utf8.decode(data)),
        onError: (e) => onStatus("⚠️ Error: $e"),
        onDone: () => onStatus("❌ Disconnected from $ip"),
      );
    } catch (e) {
      onStatus("❌ Connection failed: $e");
    }
  }

  /// Handle received data — update local ObjectBox
  void _onDataReceived(String message) {
    try {
      final decoded = json.decode(message);
      if (decoded is List) {
        for (final item in decoded) _saveOrUpdateProduct(item);
      }
    } catch (e) {
      print("❌ Data parse error: $e");
    }
  }

  /// Save or update product
  void _saveOrUpdateProduct(Map<String, dynamic> data) {
    final existing = productBox
        .query(Product_.sku.equals(data['sku'] as String))
        .build()
        .find();

    final product = Product(
      id: existing.isNotEmpty ? existing.first.id : 0,
      name: data['name'],
      sku: data['sku'],
      locationShelves: data['locationShelves'],
      locationLevel: data['locationLevel'],
      quantity: data['quantity'],
      recordTime: data['recordTime'],
    );
    productBox.put(product);
  }

  /// Broadcast local DB contents to all peers
  void broadcastData(void Function(String) onStatus) {
    if (!isConnected && _clients.isEmpty) return;

    final data = productBox
        .getAll()
        .map((p) => {
      "id": p.id,
      "name": p.name,
      "sku": p.sku,
      "locationShelves": p.locationShelves,
      "locationLevel": p.locationLevel,
      "quantity": p.quantity,
      "recordTime": p.recordTime,
    })
        .toList();

    final jsonData = json.encode(data);
    for (final c in _clients) {
      c.write(jsonData);
    }
    _clientSocket?.write(jsonData);
    onStatus("📤 Synced ${data.length} products");
  }

  /// Notify peers of local DB change (called when user edits/creates)
  void notifyChange() {
    _dbWatcher.add(null);
  }

  /// Stop everything
  void stop(void Function(String) onStatus) {
    for (final c in _clients) {
      c.destroy();
    }
    _clientSocket?.destroy();
    _server?.close();
    _mdns.stop();
    _autoSyncTimer?.cancel();
    _foundPeers.clear();
    _peersStreamController.add([]);
    isRunning = false;
    isConnected = false;
    onStatus("🛑 Peer sync stopped");
  }
}
