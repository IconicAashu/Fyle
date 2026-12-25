import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/storage_repository.dart';
import '../../../data/services/native_platform_service.dart';
import '../../../domain/models/file_category.dart';
import '../../../domain/models/file_entry.dart';
import '../../../state/trash_controller.dart';
import '../../core/motion/fyle_physics.dart';
import 'audio_player_sheet.dart';
import 'image_viewer_screen.dart';
import 'video_player_screen.dart';

bool isBuiltInMedia(FileEntry entry) {
  if (entry.isDirectory) return false;
  final cat = entry.category;
  if (cat == FileCategory.images) {
    return entry.extension != 'svg';
  }
  return cat == FileCategory.videos || cat == FileCategory.audio;
}

/// Opens Images, Videos, and Audio in Fyle's built-in viewers/players by default,
/// falling back cleanly to the system `"Open With"` handler for all other types.
Future<void> openEntryInFyleViewer(
  BuildContext context, {
  required FileEntry entry,
  required List<FileEntry> siblings,
  required NativePlatformService nativeService,
  StorageRepository? repository,
  TrashController? trashController,
  VoidCallback? onDeleted,
  bool allowDelete = true,
}) async {
  final cat = entry.category;
  if (cat == FileCategory.images && entry.extension != 'svg') {
    final images = siblings
        .where((e) => !e.isDirectory && e.category == FileCategory.images && e.extension != 'svg')
        .toList();
    if (images.isEmpty) images.add(entry);
    final idx = images.indexWhere((e) => e.path == entry.path);
    await Navigator.of(context).push(
      FylePhysics.pageRoute<void>(
        (_) => ImageViewerScreen(
          entries: images,
          initialIndex: idx >= 0 ? idx : 0,
          nativeService: nativeService,
          repository: repository,
          trashController: trashController,
          onDeleted: onDeleted,
          allowDelete: allowDelete,
        ),
      ),
    );
    return;
  }

  if (cat == FileCategory.videos) {
    await Navigator.of(context).push(
      FylePhysics.pageRoute<void>(
        (_) => VideoPlayerScreen(
          entry: entry,
          nativeService: nativeService,
        ),
      ),
    );
    return;
  }

  if (cat == FileCategory.audio) {
    final tracks = siblings
        .where((e) => !e.isDirectory && e.category == FileCategory.audio)
        .toList();
    if (tracks.isEmpty) tracks.add(entry);
    final idx = tracks.indexWhere((e) => e.path == entry.path);
    await showAudioPlayerSheet(
      context,
      tracks: tracks,
      initialIndex: idx >= 0 ? idx : 0,
      nativeService: nativeService,
    );
    return;
  }

  await nativeService.openFile(entry.path);
}
