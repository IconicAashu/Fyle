import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/services/native_platform_service.dart';
import '../data/services/wifi_bridge_service.dart';
import '../domain/models/file_entry.dart';
import '../domain/models/transfer_item.dart';
import 'app_controller.dart';

class WifiBridgeController extends ChangeNotifier {
  WifiBridgeController({
    required AppController appController,
    required NativePlatformService nativeService,
  })  : _app = appController,
        _nativeService = nativeService {
    _service = WifiBridgeService(
      nativeService: nativeService,
      thumbnailCache: appController.thumbnailCache,
      onStatsChanged: (next) {
        _stats = next;
        notifyListeners();
      },
      onTransferUpdated: recordTransferUpdate,
      onSharedQueueChanged: (next) {
        _sharedQueue = next;
        notifyListeners();
      },
      onFilesMutated: _app.bumpStorageRevision,
    );
    _pinCode = WifiBridgeService.generateRandomPin();
    _stopSub = nativeService.bridgeStoppedFromNotificationStream.listen((_) {
      if (_isRunning) {
        stop();
      }
    });
  }

  static const int maxHistoryItems = 50;

  final AppController _app;
  final NativePlatformService _nativeService;
  late final WifiBridgeService _service;
  StreamSubscription<void>? _stopSub;

  bool _isRunning = false;
  bool get isRunning => _isRunning;

  bool _isTransitioning = false;
  bool get isTransitioning => _isTransitioning;

  String _url = '';
  String get url => _url;

  bool _pinEnabled = false;
  bool get pinEnabled => _pinEnabled;

  String _pinCode = '4821';
  String get pinCode => _pinCode;

  String? _error;
  String? get error => _error;

  BridgeTransferStats _stats = const BridgeTransferStats();
  BridgeTransferStats get stats => _stats;

  final List<TransferItem> _transfers = [];
  List<TransferItem> get transfers => List.unmodifiable(_transfers);

  List<SharedQueueItem> _sharedQueue = const [];
  List<SharedQueueItem> get sharedQueue => List.unmodifiable(_sharedQueue);

  List<TransferItem> get activeTransfers =>
      _transfers.where((t) => t.isActive).toList();

  List<TransferItem> get completedTransfers =>
      _transfers.where((t) => !t.isActive).toList();

  bool get hasActiveTransfer =>
      _transfers.any((t) => t.isActive) ||
      _sharedQueue.any((q) => q.isSending);

  double get currentAggregateSpeedBytesPerSec => _transfers
      .where((t) => t.isActive)
      .fold<double>(0.0, (sum, t) => sum + t.speedBytesPerSec);

  List<SharedQueueItem> addFilesToQuickShare(List<FileEntry> entries) {
    return _service.addSharedEntries(entries);
  }

  void removeSharedItem(String id) {
    _service.removeSharedItem(id);
  }

  void clearSharedQueue() {
    _service.clearSharedQueue();
  }

  void recordTransferUpdate(TransferItem item) {
    final idx = _transfers.indexWhere((t) => t.id == item.id);
    if (idx >= 0) {
      _transfers[idx] = item;
    } else {
      _transfers.insert(0, item);
      if (_transfers.length > maxHistoryItems) {
        _transfers.removeRange(maxHistoryItems, _transfers.length);
      }
    }
    notifyListeners();
  }

  void clearHistory() {
    final before = _transfers.length;
    _transfers.removeWhere((t) => !t.isActive);
    if (_transfers.length != before) {
      notifyListeners();
    }
  }

  Future<bool> openTransferFile(TransferItem item) =>
      _nativeService.openFile(item.filePath);

  Future<void> toggle() async {
    if (_isRunning) {
      await stop();
    } else {
      await start();
    }
  }

  Future<void> start() async {
    if (_isRunning || _isTransitioning) return;
    _isTransitioning = true;
    _error = null;
    notifyListeners();

    try {
      final activeUrl = await _service.start(
        rootPath: _app.rootPath,
        preferredPort: 8080,
        pinEnabled: _pinEnabled,
        pinCode: _pinCode,
      );
      _url = activeUrl;
      _isRunning = true;
    } catch (e) {
      _error = e.toString();
      _isRunning = false;
    } finally {
      _isTransitioning = false;
      notifyListeners();
    }
  }

  Future<void> stop() async {
    if (!_isRunning && !_isTransitioning) return;
    _isTransitioning = true;
    notifyListeners();

    try {
      await _service.stop();
      _isRunning = false;
      _url = '';
    } finally {
      _isTransitioning = false;
      notifyListeners();
    }
  }

  void setPinEnabled(bool enabled) {
    _pinEnabled = enabled;
    _service.configurePin(enabled: _pinEnabled, code: _pinCode);
    notifyListeners();
  }

  void regeneratePin() {
    _pinCode = WifiBridgeService.generateRandomPin();
    _service.configurePin(enabled: _pinEnabled, code: _pinCode);
    notifyListeners();
  }

  void setCustomPin(String pin) {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) return;
    _pinCode = pin;
    _service.configurePin(enabled: _pinEnabled, code: _pinCode);
    notifyListeners();
  }

  @override
  void dispose() {
    _stopSub?.cancel();
    _service.stop();
    super.dispose();
  }
}
