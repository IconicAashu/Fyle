import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../data/repositories/storage_repository.dart';
import '../data/services/storage_analyzer_service.dart';
import '../domain/models/analyzer_models.dart';
import '../domain/models/browse_options.dart';
import '../domain/models/file_entry.dart';
import 'app_controller.dart';

enum AnalyzerTab { large, duplicates, empty }

enum LargeThreshold {
  mb50(50 * 1000 * 1000, '50 MB+'),
  mb100(100 * 1000 * 1000, '100 MB+'),
  mb500(500 * 1000 * 1000, '500 MB+');

  const LargeThreshold(this.bytes, this.label);
  final int bytes;
  final String label;
}

class StorageAnalyzerController extends ChangeNotifier {
  StorageAnalyzerController({
    required this._appController,
    required this._repository,
    StorageAnalyzerService? analyzerService,
  }) : _analyzer = analyzerService ?? const StorageAnalyzerService();

  final AppController _appController;
  final StorageRepository _repository;
  final StorageAnalyzerService _analyzer;

  AnalyzerTab _activeTab = AnalyzerTab.large;
  AnalyzerTab get activeTab => _activeTab;

  LargeThreshold _threshold = LargeThreshold.mb50;
  LargeThreshold get threshold => _threshold;

  bool _isScanning = false;
  bool get isScanning => _isScanning;

  bool _hasScanned = false;
  bool get hasScanned => _hasScanned;

  String? _error;
  String? get error => _error;

  StorageScanProgress _progress = const StorageScanProgress(
    phase: 'Ready',
    filesScanned: 0,
    foldersScanned: 0,
  );
  StorageScanProgress get progress => _progress;

  StorageScanResult _result = const StorageScanResult.empty();
  StorageScanResult get result => _result;

  final LinkedHashSet<String> _selectedPaths = LinkedHashSet();
  Set<String> get selectedPaths => Set.unmodifiable(_selectedPaths);

  List<FileEntry> get filteredLargeFiles => _result.largeFiles
      .where((f) => f.sizeBytes >= _threshold.bytes)
      .toList();

  List<FileEntry> get selectedEntries {
    final map = <String, FileEntry>{};
    for (final f in _result.largeFiles) {
      map[f.path] = f;
    }
    for (final g in _result.duplicateGroups) {
      for (final f in g.files) {
        map[f.path] = f;
      }
    }
    for (final d in _result.emptyFolders) {
      map[d.path] = d;
    }
    return _selectedPaths
        .map((p) => map[p])
        .whereType<FileEntry>()
        .toList();
  }

  int get selectedCount => _selectedPaths.length;

  int get selectedBytes =>
      selectedEntries.fold<int>(0, (sum, e) => sum + e.sizeBytes);

  void setTab(AnalyzerTab tab) {
    if (tab == _activeTab) return;
    _activeTab = tab;
    _selectedPaths.clear();
    notifyListeners();
  }

  void setThreshold(LargeThreshold next) {
    if (next == _threshold) return;
    _threshold = next;
    _selectedPaths.clear();
    notifyListeners();
  }

  Future<void> scan() async {
    if (_isScanning) return;
    _isScanning = true;
    _error = null;
    _selectedPaths.clear();
    _progress = const StorageScanProgress(
      phase: 'Scanning storage',
      filesScanned: 0,
      foldersScanned: 0,
    );
    notifyListeners();

    try {
      final res = await _analyzer.scanInBackground(
        rootPath: _appController.rootPath,
        largeThresholdBytes: LargeThreshold.mb50.bytes,
        onProgress: (p) {
          _progress = p;
          notifyListeners();
        },
      );
      _result = res;
      _hasScanned = true;
    } catch (e) {
      _error = e.toString();
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  void toggleSelection(FileEntry entry) {
    if (_selectedPaths.contains(entry.path)) {
      _selectedPaths.remove(entry.path);
    } else {
      _selectedPaths.add(entry.path);
    }
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedPaths.isEmpty) return;
    _selectedPaths.clear();
    notifyListeners();
  }

  void selectDuplicateExtras({required bool keepNewest}) {
    _selectedPaths.clear();
    for (final group in _result.duplicateGroups) {
      if (group.files.length < 2) continue;
      final sorted = List<FileEntry>.of(group.files)
        ..sort((a, b) => a.modifiedAt.compareTo(b.modifiedAt));
      if (keepNewest) {
        for (var i = 0; i < sorted.length - 1; i++) {
          _selectedPaths.add(sorted[i].path);
        }
      } else {
        for (var i = 1; i < sorted.length; i++) {
          _selectedPaths.add(sorted[i].path);
        }
      }
    }
    notifyListeners();
  }

  void selectAllEmptyFolders() {
    if (_selectedPaths.length == _result.emptyFolders.length &&
        _result.emptyFolders.isNotEmpty) {
      _selectedPaths.clear();
    } else {
      _selectedPaths
        ..clear()
        ..addAll(_result.emptyFolders.map((e) => e.path));
    }
    notifyListeners();
  }

  Future<OperationResult> deleteSelected() async {
    final items = selectedEntries;
    if (items.isEmpty) {
      return const OperationResult(successCount: 0, failureCount: 0);
    }
    final res = await _repository.deleteEntries(items);
    final deletedSet = res.affectedPaths.toSet();

    _result = StorageScanResult(
      largeFiles: _result.largeFiles
          .where((e) => !deletedSet.contains(e.path))
          .toList(),
      duplicateGroups: _result.duplicateGroups
          .map((g) => DuplicateGroup(
                hash: g.hash,
                fileSizeBytes: g.fileSizeBytes,
                files: g.files.where((f) => !deletedSet.contains(f.path)).toList(),
              ))
          .where((g) => g.files.length > 1)
          .toList(),
      emptyFolders: _result.emptyFolders
          .where((e) => !deletedSet.contains(e.path))
          .toList(),
      filesScanned: _result.filesScanned,
      foldersScanned: _result.foldersScanned,
      elapsed: _result.elapsed,
    );

    _selectedPaths.clear();
    _appController.bumpStorageRevision();
    notifyListeners();
    return res;
  }

  Future<bool> openFile(FileEntry entry) => _repository.openFile(entry.path);
}
