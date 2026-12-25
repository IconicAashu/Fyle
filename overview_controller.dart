import 'package:flutter/foundation.dart';

import '../data/repositories/storage_repository.dart';
import '../domain/models/file_category.dart';
import '../domain/models/file_entry.dart';
import '../domain/models/storage_info.dart';

class OverviewController extends ChangeNotifier {
  OverviewController({required this._repository});

  final StorageRepository _repository;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasLoaded = false;
  bool get hasLoaded => _hasLoaded;

  StorageVolumeInfo _volumeInfo = const StorageVolumeInfo.empty();
  StorageVolumeInfo get volumeInfo => _volumeInfo;

  List<CategorySummary> _categories = FileCategory.values
      .map((c) => CategorySummary(category: c, count: 0, totalBytes: 0))
      .toList();
  List<CategorySummary> get categories => _categories;

  List<FileEntry> _recentFiles = const [];
  List<FileEntry> get recentFiles => _recentFiles;

  int get categorizedTotalBytes =>
      _categories.fold<int>(0, (sum, c) => sum + c.totalBytes);

  Future<void> load({bool force = false}) async {
    if (_isLoading && !force) return;
    _isLoading = true;
    notifyListeners();

    try {
      final results = await Future.wait<Object>([
        _repository.getStorageStats(),
        _repository.getCategorySummaries(),
        _repository.getRecentFiles(limit: 15),
      ]);
      _volumeInfo = results[0] as StorageVolumeInfo;
      _categories = results[1] as List<CategorySummary>;
      _recentFiles = results[2] as List<FileEntry>;
      _hasLoaded = true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> openFile(FileEntry entry) => _repository.openFile(entry.path);

  Future<bool> shareFile(FileEntry entry) => _repository.shareFiles([entry]);
}
