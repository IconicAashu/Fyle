import 'dart:convert';
import 'dart:io';

import 'file_system_service.dart';

class UpdateInfo {
  const UpdateInfo({
    required this.tagName,
    required this.version,
    required this.releaseNotes,
    required this.htmlUrl,
    this.apkDownloadUrl,
    this.apkSizeBytes = 0,
  });

  final String tagName;
  final String version;
  final String releaseNotes;
  final String htmlUrl;
  final String? apkDownloadUrl;
  final int apkSizeBytes;
}

class UpdaterService {
  const UpdaterService();

  static const String currentVersion = '1.0.0';
  static const String repoReleasesApiUrl =
      'https://api.github.com/repos/IconicAashu/Fyle/releases/latest';
  static const String repoUrl = 'https://github.com/IconicAashu/Fyle';

  /// Compares two semantic versions (strips leading `v` and ignores build metadata).
  /// Returns `> 0` if [a] > [b], `< 0` if [a] < [b], `0` if equal.
  static int compareSemVer(String a, String b) {
    final cleanA = _stripPrefix(a);
    final cleanB = _stripPrefix(b);

    final mainA = cleanA.split('-').first.split('+').first;
    final mainB = cleanB.split('-').first.split('+').first;

    final partsA = mainA.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final partsB = mainB.split('.').map((p) => int.tryParse(p) ?? 0).toList();

    final maxLen = partsA.length > partsB.length ? partsA.length : partsB.length;
    for (var i = 0; i < maxLen; i++) {
      final va = i < partsA.length ? partsA[i] : 0;
      final vb = i < partsB.length ? partsB[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }

    // Handle pre-release tag: 1.0.0 > 1.0.0-beta.1
    final preA = cleanA.contains('-');
    final preB = cleanB.contains('-');
    if (preA && !preB) return -1;
    if (!preA && preB) return 1;
    return 0;
  }

  static String _stripPrefix(String version) {
    final trimmed = version.trim();
    if (trimmed.startsWith('v') || trimmed.startsWith('V')) {
      return trimmed.substring(1);
    }
    return trimmed;
  }

  static bool isNewerVersion(String remoteVersion, String localVersion) {
    return compareSemVer(remoteVersion, localVersion) > 0;
  }

  Future<UpdateInfo?> checkForUpdate({
    String localVersion = currentVersion,
  }) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
    try {
      final req = await client.getUrl(Uri.parse(repoReleasesApiUrl));
      req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
      req.headers.set(HttpHeaders.userAgentHeader, 'Fyle-Android/$localVersion');

      final res = await req.close().timeout(const Duration(seconds: 12));
      if (res.statusCode != HttpStatus.ok) return null;

      final body = await utf8.decoder.bind(res).join();
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, dynamic>) return null;

      final tag = (decoded['tag_name'] as String?) ?? '';
      if (tag.isEmpty || !isNewerVersion(tag, localVersion)) {
        return null;
      }

      String? apkUrl;
      var apkSize = 0;
      final assets = decoded['assets'];
      if (assets is List) {
        for (final asset in assets) {
          if (asset is Map<String, dynamic>) {
            final name = (asset['name'] as String?) ?? '';
            if (name.toLowerCase().endsWith('.apk')) {
              apkUrl = asset['browser_download_url'] as String?;
              apkSize = (asset['size'] as num?)?.toInt() ?? 0;
              break;
            }
          }
        }
      }

      return UpdateInfo(
        tagName: tag,
        version: _stripPrefix(tag),
        releaseNotes: (decoded['body'] as String?)?.trim() ?? '',
        htmlUrl: (decoded['html_url'] as String?) ?? repoUrl,
        apkDownloadUrl: apkUrl,
        apkSizeBytes: apkSize,
      );
    } catch (_) {
      return null;
    } finally {
      client.close();
    }
  }

  Future<String> downloadApk({
    required String url,
    required String cacheDir,
    required String version,
    void Function(int received, int total)? onProgress,
  }) async {
    final updatesDir = Directory(FileSystemService.joinPath(cacheDir, 'updates'));
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }
    final destFile = File(
      FileSystemService.joinPath(updatesDir.path, 'Fyle-v$version.apk'),
    );

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(url));
      req.headers.set(HttpHeaders.userAgentHeader, 'Fyle-Android/$currentVersion');
      final res = await req.close();
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('Download failed (${res.statusCode})');
      }

      final total = res.contentLength;
      var received = 0;
      final sink = destFile.openWrite();
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          received += chunk.length;
          onProgress?.call(received, total);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      return destFile.path;
    } finally {
      client.close();
    }
  }
}
