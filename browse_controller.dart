import 'dart:async';
import 'dart:collection';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/repositories/storage_repository.dart';
import '../domain/models/browse_options.dart';
import '../domain/models/file_entry.dart';
import '../domain/models/storage_info.dart';
import 'app_controller.dart';

class BrowseController extends ChangeNotifier {
  BrowseController({
    required AppController appController,
    required this._repository,
  })  : _app = appController,
        _currentPath = appController.rootPath;

  final AppController _app;
  final StorageRepository _repository;

  String _currentPath;
  String get currentPath => _currentPath;

  List<FileEntry> _entries = const [];
  List<FileEntry> get entries => _entries;

  List<FileEntry> _searchResults = const [];
  bool _isSearching = false;
  bool get isSearching => _isSearching;

  String _searchQuery = '';
  String get searchQuery => _searchQuery;

  bool _searchGlobal = false;
  bool get searchGlobal => _searchGlobal;

  bool _isSearchBarVisible = false;
  bool get isSearchBarVisible => _isSearchBarVisible;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _isOperating = false;
  bool get isOperating => _isOperating;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  final LinkedHashSet<String> _selectedPaths = LinkedHashSet();
  Set<String> get selectedPaths => Set.unmodifiable(_selectedPaths);
  bool get isMultiSelectMode => _selectedPaths.isNotEmpty;
  int get selectedCount => _selectedPaths.length;

  Timer? _searchDebounce;
  int _loadToken = 0;

  ViewMode get viewMode => _app.preferences.viewMode;
  SortField get sortField => _app.preferences.sortField;
  SortDirection get sortDirection => _app.preferences.sortDirection;
  bool get showHidden => _app.preferences.showHidden;

  List<FileEntry> get visibleEntries =>
      (_isSearchBarVisible && _searchQuery.trim().isNotEmpty)
          ? _searchResults
          : _entries;

  List<FileEntry> get selectedEntries =>
      visibleEntries.where((e) => _selectedPaths.contains(e.path)).toList();

  bool get canNavigateUp => _currentPath != _app.rootPath && _currentPath != '/';

  List<BreadcrumbSegment> get breadcrumbs {
    final root = _app.rootPath;
    if (_currentPath == root || !_currentPath.startsWith(root)) {
      return [BreadcrumbSegment(label: 'Internal', path: root)];
    }
    final relative = _currentPath.substring(root.length);
    final segments = relative.split('/').where((s) => s.isNotEmpty).toList();
    final result = <BreadcrumbSegment>[
      BreadcrumbSegment(label: 'Internal', path: root),
    ];
    var acc = root;
    for (final seg in segments) {
      acc = '$acc/$seg';
      result.add(BreadcrumbSegment(label: seg, path: acc));
    }
    return result;
  }

  Future<void> initializeRoot() async {
    _currentPath = _app.rootPath;
    await loadCurrentDirectory();
  }

  Future<void> loadCurrentDirectory({bool keepSelection = false}) async {
    final token = ++_loadToken;
    _isLoading = true;
    _errorMessage = null;
    if (!keepSelection) _selectedPaths.clear();
    notifyListeners();

    try {
      final list = await _repository.listDirectory(
        _currentPath,
        showHidden: showHidden,
        sortField: sortField,
        sortDirection: sortDirection,
      );
      if (token != _loadToken) return;
      _entries = list;
    } catch (e) {
      if (token != _loadToken) return;
      _errorMessage = e.toString();
      _entries = const [];
    } finally {
      if (token == _loadToken) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> navigateTo(String path) async {
    if (_isSearchBarVisible) {
      closeSearch();
    }
    _currentPath = path;
    _selectedPaths.clear();
    await loadCurrentDirectory();
  }

  Future<bool> navigateUp() async {
    if (isMultiSelectMode) {
      clearSelection();
      return true;
    }
    if (_isSearchBarVisible) {
      closeSearch();
      return true;
    }
    if (!canNavigateUp) return false;
    final parent = _parentOf(_currentPath);
    if (!parent.startsWith(_app.rootPath) && parent != _app.rootPath) {
      await navigateTo(_app.rootPath);
    } else {
      await navigateTo(parent);
    }
    return true;
  }

  Future<void> openEntry(FileEntry entry) async {
    if (isMultiSelectMode) {
      toggleSelection(entry);
      return;
    }
    if (entry.isDirectory) {
      await navigateTo(entry.path);
    } else {
      await _repository.openFile(entry.path);
    }
  }

  void toggleViewMode() {
    final next = viewMode == ViewMode.list ? ViewMode.grid : ViewMode.list;
    _app.updatePreferences(_app.preferences.copyWith(viewMode: next));
    notifyListeners();
  }

  void setSort(SortField field) {
    final nextDir = (field == sortField)
        ? (sortDirection == SortDirection.ascending
            ? SortDirection.descending
            : SortDirection.ascending)
        : (field == SortField.date || field == SortField.size
            ? SortDirection.descending
            : SortDirection.ascending);
    _app.updatePreferences(
      _app.preferences.copyWith(sortField: field, sortDirection: nextDir),
    );
    _entries = _repository.sortEntries(
      _entries,
      sortField: field,
      sortDirection: nextDir,
    );
    _searchResults = _repository.sortEntries(
      _searchResults,
      sortField: field,
      sortDirection: nextDir,
    );
    notifyListeners();
  }

  Future<void> toggleShowHidden() async {
    final next = !showHidden;
    _app.updatePreferences(_app.preferences.copyWith(showHidden: next));
    if (_isSearchBarVisible && _searchQuery.trim().isNotEmpty) {
      await _executeSearch(_searchQuery);
    } else {
      await loadCurrentDirectory();
    }
  }

  void openSearch() {
    _isSearchBarVisible = true;
    notifyListeners();
  }

  void closeSearch() {
    _searchDebounce?.cancel();
    _isSearchBarVisible = false;
    _searchQuery = '';
    _searchResults = const [];
    _isSearching = false;
    notifyListeners();
  }

  void setSearchGlobal(bool global) {
    if (_searchGlobal == global) return;
    _searchGlobal = global;
    notifyListeners();
    if (_searchQuery.trim().isNotEmpty) {
      _executeSearch(_searchQuery);
    }
  }

  void onSearchQueryChanged(String value) {
    _searchQuery = value;
    _searchDebounce?.cancel();
    if (value.trim().isEmpty) {
      _searchResults = const [];
      _isSearching = false;
      notifyListeners();
      return;
    }
    _isSearching = true;
    notifyListeners();
    _searchDebounce = Timer(const Duration(milliseconds: 220), () {
      _executeSearch(value);
    });
  }

  Future<void> _executeSearch(String query) async {
    final token = ++_loadToken;
    _isSearching = true;
    notifyListeners();

    try {
      final results = await _repository.search(
        query,
        currentDirectory: _currentPath,
        isGlobal: _searchGlobal,
        showHidden: showHidden,
        sortField: sortField,
        sortDirection: sortDirection,
      );
      if (token != _loadToken) return;
      _searchResults = results;
    } finally {
      if (token == _loadToken) {
        _isSearching = false;
        notifyListeners();
      }
    }
  }

  void startSelection(FileEntry entry) {
    _selectedPaths.add(entry.path);
    notifyListeners();
  }

  void toggleSelection(FileEntry entry) {
    if (_selectedPaths.contains(entry.path)) {
      _selectedPaths.remove(entry.path);
    } else {
      _selectedPaths.add(entry.path);
    }
    notifyListeners();
  }

  void selectAll() {
    if (_selectedPaths.length == visibleEntries.length) {
      _selectedPaths.clear();
    } else {
      _selectedPaths
        ..clear()
        ..addAll(visibleEntries.map((e) => e.path));
    }
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedPaths.isEmpty) return;
    _selectedPaths.clear();
    notifyListeners();
  }

  void queueCopy() {
    final items = selectedEntries;
    if (items.isEmpty) return;
    _app.setClipboard(items, ClipboardOperation.copy);
    _selectedPaths.clear();
    notifyListeners();
  }

  void queueMove() {
    final items = selectedEntries;
    if (items.isEmpty) return;
    _app.setClipboard(items, ClipboardOperation.move);
    _selectedPaths.clear();
    notifyListeners();
  }

  Future<OperationResult> pasteClipboardHere() async {
    final clip = _app.clipboard;
    if (clip == null || clip.isEmpty) {
      return const OperationResult(successCount: 0, failureCount: 0);
    }
    _isOperating = true;
    notifyListeners();

    try {
      final result = clip.isMove
          ? await _repository.moveEntries(clip.entries, _currentPath)
          : await _repository.copyEntries(clip.entries, _currentPath);
      _app.clearClipboard();
      _app.bumpStorageRevision();
      await loadCurrentDirectory();
      return result;
    } finally {
      _isOperating = false;
      notifyListeners();
    }
  }

  Future<String?> createFolder(String name) async {
    try {
      await _repository.createFolder(_currentPath, name);
      _app.bumpStorageRevision();
      await loadCurrentDirectory();
      return null;
    } on FileSystemException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<String?> renameSelected(String newName) async {
    final items = selectedEntries;
    if (items.length != 1) return 'Select a single item to rename';
    try {
      await _repository.renameEntry(items.first, newName);
      _selectedPaths.clear();
      _app.bumpStorageRevision();
      await loadCurrentDirectory();
      return null;
    } on FileSystemException catch (e) {
      return e.message;
    } catch (e) {
      return e.toString();
    }
  }

  Future<OperationResult> deleteSelected() async {
    final items = selectedEntries;
    if (items.isEmpty) {
      return const OperationResult(successCount: 0, failureCount: 0);
    }
    _isOperating = true;
    notifyListeners();
    try {
      final result = await _repository.deleteEntries(items);
      _selectedPaths.clear();
      _app.bumpStorageRevision();
      if (_isSearchBarVisible && _searchQuery.trim().isNotEmpty) {
        await _executeSearch(_searchQuery);
      } else {
        await loadCurrentDirectory();
      }
      return result;
    } finally {
      _isOperating = false;
      notifyListeners();
    }
  }

  Future<bool> shareSelected() async {
    final items = selectedEntries;
    if (items.isEmpty) return false;
    final ok = await _repository.shareFiles(items);
    if (ok) {
      clearSelection();
    }
    return ok;
  }

  Future<DirectoryStats> computeDirectoryStats(String path) =>
      _repository.computeDirectoryStats(path);

  String _parentOf(String path) {
    final normalized = path.endsWith('/') && path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return '/';
    return normalized.substring(0, idx);
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }
}

class BreadcrumbSegment {
  const BreadcrumbSegment({required this.label, required this.path});

  final String label;
  final String path;
}
