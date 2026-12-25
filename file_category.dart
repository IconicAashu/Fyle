enum FileCategory {
  images('images', 'Images'),
  videos('videos', 'Videos'),
  audio('audio', 'Audio'),
  documents('documents', 'Documents'),
  apks('apks', 'APKs'),
  archives('archives', 'Archives');

  const FileCategory(this.id, this.label);

  final String id;
  final String label;

  static const Set<String> _imageExts = {
    'jpg', 'jpeg', 'png', 'gif', 'webp', 'bmp', 'heic', 'heif', 'avif', 'svg', 'raw', 'dng',
  };
  static const Set<String> _videoExts = {
    'mp4', 'mkv', 'mov', 'avi', 'webm', 'flv', 'wmv', '3gp', 'm4v', 'ts',
  };
  static const Set<String> _audioExts = {
    'mp3', 'm4a', 'aac', 'wav', 'flac', 'ogg', 'opus', 'wma', 'amr', 'mid',
  };
  static const Set<String> _documentExts = {
    'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'odt', 'ods', 'odp',
    'txt', 'md', 'rtf', 'csv', 'json', 'xml', 'yaml', 'yml', 'log', 'epub', 'html', 'htm',
  };
  static const Set<String> _apkExts = {'apk', 'apks', 'xapk'};
  static const Set<String> _archiveExts = {
    'zip', 'rar', '7z', 'tar', 'gz', 'bz2', 'xz', 'tgz', 'zst', 'iso',
  };

  static FileCategory? fromId(String id) {
    for (final cat in FileCategory.values) {
      if (cat.id == id) return cat;
    }
    return null;
  }

  static FileCategory? fromExtensionAndMime(String extension, String mimeType) {
    final ext = extension.toLowerCase();
    final mime = mimeType.toLowerCase();
    if (_apkExts.contains(ext) || mime == 'application/vnd.android.package-archive') {
      return FileCategory.apks;
    }
    if (_archiveExts.contains(ext) ||
        mime == 'application/zip' ||
        mime == 'application/x-rar-compressed' ||
        mime == 'application/vnd.rar' ||
        mime == 'application/x-7z-compressed' ||
        mime == 'application/x-tar' ||
        mime == 'application/gzip') {
      return FileCategory.archives;
    }
    if (_imageExts.contains(ext) || mime.startsWith('image/')) {
      return FileCategory.images;
    }
    if (_videoExts.contains(ext) || mime.startsWith('video/')) {
      return FileCategory.videos;
    }
    if (_audioExts.contains(ext) || mime.startsWith('audio/')) {
      return FileCategory.audio;
    }
    if (_documentExts.contains(ext) || mime.startsWith('text/') || mime == 'application/pdf') {
      return FileCategory.documents;
    }
    return null;
  }
}
