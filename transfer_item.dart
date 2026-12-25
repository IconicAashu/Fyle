import 'file_entry.dart';

enum TransferDirection { incoming, outgoing }

enum TransferStatus { active, completed, failed }

class TransferItem {
  const TransferItem({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.direction,
    required this.bytesTransferred,
    required this.totalBytes,
    required this.speedBytesPerSec,
    required this.status,
    required this.timestamp,
  });

  final String id;
  final String fileName;
  final String filePath;
  final TransferDirection direction;
  final int bytesTransferred;
  final int totalBytes;
  final double speedBytesPerSec;
  final TransferStatus status;
  final DateTime timestamp;

  bool get isIncoming => direction == TransferDirection.incoming;
  bool get isActive => status == TransferStatus.active;
  bool get isCompleted => status == TransferStatus.completed;
  bool get isFailed => status == TransferStatus.failed;

  double get progressFraction {
    if (status == TransferStatus.completed) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (bytesTransferred / totalBytes).clamp(0.0, 1.0);
  }

  FileEntry toFileEntry() => FileEntry(
        path: filePath,
        name: fileName,
        sizeBytes: totalBytes > 0 ? totalBytes : bytesTransferred,
        modifiedAt: timestamp,
        isDirectory: false,
      );

  TransferItem copyWith({
    String? fileName,
    String? filePath,
    int? bytesTransferred,
    int? totalBytes,
    double? speedBytesPerSec,
    TransferStatus? status,
    DateTime? timestamp,
  }) {
    return TransferItem(
      id: id,
      fileName: fileName ?? this.fileName,
      filePath: filePath ?? this.filePath,
      direction: direction,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      status: status ?? this.status,
      timestamp: timestamp ?? this.timestamp,
    );
  }
}

enum SharedQueueStatus { ready, sending, sent, failed }

class SharedQueueItem {
  const SharedQueueItem({
    required this.id,
    required this.fileName,
    required this.filePath,
    required this.sizeBytes,
    required this.addedAt,
    this.mimeType = '',
    this.status = SharedQueueStatus.ready,
    this.bytesTransferred = 0,
    this.speedBytesPerSec = 0,
  });

  final String id;
  final String fileName;
  final String filePath;
  final int sizeBytes;
  final DateTime addedAt;
  final String mimeType;
  final SharedQueueStatus status;
  final int bytesTransferred;
  final double speedBytesPerSec;

  bool get isReady => status == SharedQueueStatus.ready;
  bool get isSending => status == SharedQueueStatus.sending;
  bool get isSent => status == SharedQueueStatus.sent;
  bool get isFailed => status == SharedQueueStatus.failed;

  double get progressFraction {
    if (status == SharedQueueStatus.sent) return 1.0;
    if (sizeBytes <= 0) return 0.0;
    return (bytesTransferred / sizeBytes).clamp(0.0, 1.0);
  }

  FileEntry toFileEntry() => FileEntry(
        path: filePath,
        name: fileName,
        sizeBytes: sizeBytes,
        modifiedAt: addedAt,
        isDirectory: false,
        mimeType: mimeType,
      );

  bool get hasThumbnail => toFileEntry().thumbnailKind != null;

  String get extension => toFileEntry().extension;

  SharedQueueItem copyWith({
    SharedQueueStatus? status,
    int? bytesTransferred,
    double? speedBytesPerSec,
    int? sizeBytes,
  }) {
    return SharedQueueItem(
      id: id,
      fileName: fileName,
      filePath: filePath,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      addedAt: addedAt,
      mimeType: mimeType,
      status: status ?? this.status,
      bytesTransferred: bytesTransferred ?? this.bytesTransferred,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
    );
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'name': fileName,
        'sizeBytes': sizeBytes,
        'mimeType': mimeType,
        'hasThumbnail': hasThumbnail,
        'addedAtMs': addedAt.millisecondsSinceEpoch,
        'status': status.name,
        'bytesTransferred': bytesTransferred,
        'speedBytesPerSec': speedBytesPerSec,
      };
}
