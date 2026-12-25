import 'file_category.dart';

class FileEntry {
  const FileEntry({
    required this.path,
    required this.name,
    required this.sizeBytes,
    required this.modifiedAt,
    required this.isDirectory,
    this.mimeType = '',
  });

  factory FileEntry.fromMap(Map<Object?, Object?> map) {
    final path = (map['path'] as String?) ?? '';
    final name = (map['name'] as String?) ?? _extractName(path);
    final size = (map['sizeBytes'] as num?)?.toInt() ?? 0;
    final modMs = (map['modifiedMs'] as num?)?.toInt() ?? 0;
    final isDir = (map['isDirectory'] as bool?) ?? false;
    final mime = (map['mimeType'] as String?) ?? '';
    return FileEntry(
      path: path,
      name: name,
      sizeBytes: size,
      modifiedAt: DateTime.fromMillisecondsSinceEpoch(modMs),
      isDirectory: isDir,
      mimeType: mime,
    );
  }

  final String path;
  final String name;
  final int sizeBytes;
  final DateTime modifiedAt;
  final bool isDirectory;
  final String mimeType;

  String get extension {
    if (isDirectory) return '';
    final dot = name.lastIndexOf('.');
    if (dot <= 0 || dot == name.length - 1) return '';
    return name.substring(dot + 1).toLowerCase();
  }

  bool get isHidden => name.startsWith('.');

  FileCategory? get category =>
      isDirectory ? null : FileCategory.fromExtensionAndMime(extension, mimeType);

  String? get thumbnailKind {
    if (isDirectory) return null;
    final cat = category;
    if (cat == FileCategory.images) {
      if (extension == 'svg') return null;
      return 'image';
    }
    if (cat == FileCategory.videos) return 'video';
    if (extension == 'apk') return 'apk';
    return null;
  }

  String get parentPath {
    final normalized = (path.endsWith('/') || path.endsWith('\\')) &&
            path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final slash = normalized.lastIndexOf('/');
    final backslash = normalized.lastIndexOf('\\');
    final idx = slash > backslash ? slash : backslash;
    if (idx <= 0) return '/';
    return normalized.substring(0, idx);
  }

  String get thumbnailCacheKey =>
      '${path}_${modifiedAt.millisecondsSinceEpoch}_$sizeBytes';

  static String _extractName(String path) {
    final trimmed = (path.endsWith('/') || path.endsWith('\\')) &&
            path.length > 1
        ? path.substring(0, path.length - 1)
        : path;
    final slash = trimmed.lastIndexOf('/');
    final backslash = trimmed.lastIndexOf('\\');
    final idx = slash > backslash ? slash : backslash;
    if (idx < 0) return trimmed;
    return trimmed.substring(idx + 1);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is FileEntry && other.path == path);

  @override
  int get hashCode => path.hashCode;
}
