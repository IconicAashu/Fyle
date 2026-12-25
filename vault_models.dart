import 'file_category.dart';

class VaultItem {
  const VaultItem({
    required this.id,
    required this.obfuscatedName,
    required this.originalName,
    required this.originalPath,
    required this.mimeType,
    required this.sizeBytes,
    required this.lockedAt,
  });

  factory VaultItem.fromJson(Map<String, dynamic> json) {
    return VaultItem(
      id: (json['id'] as String?) ?? '',
      obfuscatedName: (json['obfuscatedName'] as String?) ?? '',
      originalName: (json['originalName'] as String?) ?? 'file',
      originalPath: (json['originalPath'] as String?) ?? '',
      mimeType: (json['mimeType'] as String?) ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      lockedAt: DateTime.fromMillisecondsSinceEpoch(
        (json['lockedAtMs'] as num?)?.toInt() ?? 0,
      ),
    );
  }

  final String id;
  final String obfuscatedName;
  final String originalName;
  final String originalPath;
  final String mimeType;
  final int sizeBytes;
  final DateTime lockedAt;

  String get extension {
    final dot = originalName.lastIndexOf('.');
    if (dot <= 0 || dot == originalName.length - 1) return '';
    return originalName.substring(dot + 1).toLowerCase();
  }

  FileCategory? get category =>
      FileCategory.fromExtensionAndMime(extension, mimeType);

  String get originalParentPath {
    final clean = originalPath.replaceAll('\\', '/');
    final idx = clean.lastIndexOf('/');
    if (idx <= 0) return '';
    return clean.substring(0, idx);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'obfuscatedName': obfuscatedName,
        'originalName': originalName,
        'originalPath': originalPath,
        'mimeType': mimeType,
        'sizeBytes': sizeBytes,
        'lockedAtMs': lockedAt.millisecondsSinceEpoch,
      };
}

class VaultConfig {
  const VaultConfig({
    this.pinHash,
    this.biometricEnabled = false,
  });

  factory VaultConfig.fromJson(Map<String, dynamic> json) {
    return VaultConfig(
      pinHash: json['pinHash'] as String?,
      biometricEnabled: (json['biometricEnabled'] as bool?) ?? false,
    );
  }

  final String? pinHash;
  final bool biometricEnabled;

  bool get isSetup => pinHash != null && pinHash!.contains(':');

  VaultConfig copyWith({
    String? pinHash,
    bool? biometricEnabled,
  }) {
    return VaultConfig(
      pinHash: pinHash ?? this.pinHash,
      biometricEnabled: biometricEnabled ?? this.biometricEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'pinHash': pinHash,
        'biometricEnabled': biometricEnabled,
      };
}
