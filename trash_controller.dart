import 'package:flutter/foundation.dart';

import '../data/services/trash_service.dart';
import '../domain/models/browse_options.dart';
import '../domain/models/file_entry.dart';
import '../domain/models/trash_models.dart';
import 'app_controller.dart';

class TrashController extends ChangeNotifier {
  TrashController({
    required AppController appController,
    required TrashService trashService,
  })  : _app = appController,
        _service = trashService;

  final AppController _app;
  final TrashService _service;

  List<TrashItem> _items = const [];
  List<TrashItem> get items => _items;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isOperating = false;
  bool get isOperating => _isOperating;

  String get trashDirPath => _service.trashDirPath;

  int get totalBytes => _items.fold<int>(0, (sum, i) => sum + i.sizeBytes);

  Future<void> initialize() async {
    if (_app.filesDir.isNotEmpty) {
      _service.configure(filesDir: _app.filesDir);
    }
    await refresh();
  }

  Future<void> refresh() async {
    if (_app.filesDir.isNotEmpty && _service.trashDirPath.isEmpty) {
      _service.configure(filesDir: _app.filesDir);
    }
    _isLoading = true;
    notifyListeners();
    try {
      _items = await _service.loadManifest();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<OperationResult> moveToTrash(List<FileEntry> entries) async {
    if (_app.filesDir.isNotEmpty && _service.trashDirPath.isEmpty) {
      _service.configure(filesDir: _app.filesDir);
    }
    _isOperating = true;
    notifyListeners();
    try {
      final result = await _service.moveToTrash(entries);
      _items = await _service.loadManifest();
      _app.bumpStorageRevision();
      return result;
    } finally {
      _isOperating = false;
      notifyListeners();
    }
  }

  Future<String?> restore(TrashItem item) async {
    _isOperating = true;
    notifyListeners();
    try {
      final restored = await _service.restoreItem(
        item,
        fallbackRootPath: _app.rootPath,
      );
      _items = await _service.loadManifest();
      _app.bumpStorageRevision();
      return restored;
    } finally {
      _isOperating = false;
      notifyListeners();
    }
  }

  Future<void> deletePermanently(TrashItem item) async {
    _isOperating = true;
    notifyListeners();
    try {
      await _service.deletePermanently(item);
      _items = await _service.loadManifest();
    } finally {
      _isOperating = false;
      notifyListeners();
    }
  }

  Future<int> emptyBin() async {
    _isOperating = true;
    notifyListeners();
    try {
      final count = await _service.emptyBin();
      _items = const [];
      return count;
    } finally {
      _isOperating = false;
      notifyListeners();
    }
  }
}
