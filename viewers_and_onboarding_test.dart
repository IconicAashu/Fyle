import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyle/data/repositories/permission_repository.dart';
import 'package:fyle/data/repositories/storage_repository.dart';
import 'package:fyle/data/services/native_platform_service.dart';
import 'package:fyle/data/services/preferences_service.dart';
import 'package:fyle/data/services/thumbnail_cache_service.dart';
import 'package:fyle/domain/models/file_entry.dart';
import 'package:fyle/state/app_controller.dart';
import 'package:fyle/ui/core/theme/fyle_theme.dart';
import 'package:fyle/ui/features/onboarding/permission_onboarding_screen.dart';
import 'package:fyle/ui/features/viewers/media_viewer_launcher.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp;

class _NoOpNative extends NativePlatformService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('isBuiltInMedia routes images, videos, and audio inside Fyle (excluding SVG)', () {
    final now = DateTime.now();
    FileEntry mk(String name, {bool dir = false}) => FileEntry(
          path: '/storage/emulated/0/$name',
          name: name,
          sizeBytes: 1000,
          modifiedAt: now,
          isDirectory: dir,
        );

    expect(isBuiltInMedia(mk('photo.jpg')), isTrue);
    expect(isBuiltInMedia(mk('icon.png')), isTrue);
    expect(isBuiltInMedia(mk('vector.svg')), isFalse);
    expect(isBuiltInMedia(mk('clip.mp4')), isTrue);
    expect(isBuiltInMedia(mk('movie.mkv')), isTrue);
    expect(isBuiltInMedia(mk('song.mp3')), isTrue);
    expect(isBuiltInMedia(mk('track.flac')), isTrue);
    expect(isBuiltInMedia(mk('doc.pdf')), isFalse);
    expect(isBuiltInMedia(mk('archive.zip')), isFalse);
    expect(isBuiltInMedia(mk('DCIM', dir: true)), isFalse);
  });

  test('Native playback event and metadata models deserialize cleanly', () {
    final v = NativeVideoEvent.fromMap({
      'state': 'playing',
      'positionMs': 12500,
      'durationMs': 60000,
      'videoWidth': 1920,
      'videoHeight': 1080,
      'isPlaying': true,
      'isBuffering': false,
      'completed': false,
    });
    expect(v.isPlaying, isTrue);
    expect(v.videoWidth, 1920);
    expect(v.videoHeight, 1080);

    final a = NativeAudioEvent.fromMap({
      'state': 'completed',
      'positionMs': 180000,
      'durationMs': 180000,
      'isPlaying': false,
      'completed': true,
    });
    expect(a.completed, isTrue);
    expect(a.durationMs, 180000);

    final m = NativeAudioMetadata.fromMap({
      'title': 'Midnight Drive',
      'artist': 'Synthwave',
      'album': 'Nights',
      'durationMs': 210000,
      'albumArt': Uint8List.fromList([1, 2, 3]),
    });
    expect(m.title, 'Midnight Drive');
    expect(m.artist, 'Synthwave');
    expect(m.albumArt?.length, 3);
  });

  testWidgets('PermissionOnboardingScreen is strictly horizontally centered',
      (tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final native = _NoOpNative();
    final app = AppController(
      permissionRepository: PermissionRepository(nativeService: native),
      storageRepository: StorageRepository(nativeService: native),
      thumbnailCache: ThumbnailCacheService(nativeService: native),
      preferencesService: PreferencesService(),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: FyleTheme.light(),
        home: PermissionOnboardingScreen(appController: app),
      ),
    );
    await tester.pumpAndSettle();

    const midX = 412 / 2;
    final headlineCenter =
        tester.getCenter(find.text('Manage your files\nin a simple way'));
    final subtitleCenter = tester.getCenter(
      find.text('Organize, transfer, and protect all your\nlocal files effortlessly'),
    );
    final ctaCenter =
        tester.getCenter(find.bySemanticsLabel('Grant All Files Access'));

    expect(headlineCenter.dx, closeTo(midX, 1.5));
    expect(subtitleCenter.dx, closeTo(midX, 1.5));
    expect(ctaCenter.dx, closeTo(midX, 1.5));
  });
}
