import 'file_entry.dart';

enum ViewMode { list, grid }

enum SortField {
  name('Name'),
  date('Date'),
  size('Size'),
  type('Type');

  const SortField(this.label);
  final String label;
}

enum SortDirection { ascending, descending }

enum ClipboardOperation { copy, move }

class ClipboardState {
  const ClipboardState({
    required this.entries,
    required this.operation,
  });

  final List<FileEntry> entries;
  final ClipboardOperation operation;

  bool get isEmpty => entries.isEmpty;
  int get count => entries.length;
  bool get isMove => operation == ClipboardOperation.move;
}

class SearchScope {
  const SearchScope._(this.isGlobal);
  const SearchScope.currentDirectory() : this._(false);
  const SearchScope.global() : this._(true);

  final bool isGlobal;
}

class OperationResult {
  const OperationResult({
    required this.successCount,
    required this.failureCount,
    this.errorMessage,
    this.affectedPaths = const [],
  });

  final int successCount;
  final int failureCount;
  final String? errorMessage;
  final List<String> affectedPaths;

  bool get hasErrors => failureCount > 0;
}
