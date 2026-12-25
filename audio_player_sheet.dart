import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../data/services/native_platform_service.dart';
import '../../../domain/models/file_entry.dart';
import '../../core/motion/pressable_scale.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/fyle_haptics.dart';

/// Sleek theme-matched native Audio/Song Player modal sheet backed by Android
/// `MediaPlayer` + `MediaMetadataRetriever` (zero third-party plugins).
Future<void> showAudioPlayerSheet(
  BuildContext context, {
  required List<FileEntry> tracks,
  required int initialIndex,
  required NativePlatformService nativeService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _AudioPlayerSheetBody(
      tracks: tracks,
      initialIndex: initialIndex,
      nativeService: nativeService,
    ),
  );
}

class _AudioPlayerSheetBody extends StatefulWidget {
  const _AudioPlayerSheetBody({
    required this.tracks,
    required this.initialIndex,
    required this.nativeService,
  });

  final List<FileEntry> tracks;
  final int initialIndex;
  final NativePlatformService nativeService;

  @override
  State<_AudioPlayerSheetBody> createState() => _AudioPlayerSheetBodyState();
}

class _AudioPlayerSheetBodyState extends State<_AudioPlayerSheetBody> {
  StreamSubscription<NativeAudioEvent>? _eventSub;

  late int _currentIndex;
  NativeAudioMetadata? _meta;
  bool _isPlaying = false;
  bool _isLooping = false;
  bool _isSeeking = false;
  bool _hasError = false;
  int _positionMs = 0;
  int _durationMs = 0;

  FileEntry get _current => widget.tracks[_currentIndex];

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex.clamp(0, widget.tracks.length - 1);
    _eventSub = widget.nativeService.audioEventStream.listen(_onAudioEvent);
    _loadTrack(_currentIndex);
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    widget.nativeService.audioDispose();
    super.dispose();
  }

  Future<void> _loadTrack(int index) async {
    setState(() {
      _currentIndex = index;
      _meta = null;
      _positionMs = 0;
      _durationMs = 0;
      _hasError = false;
    });
    final track = widget.tracks[index];
    final metaFuture = widget.nativeService.audioGetMetadata(track.path);
    final ok = await widget.nativeService.audioOpen(track.path);
    final meta = await metaFuture;
    if (!mounted) return;
    setState(() {
      _meta = meta;
      if (meta != null && meta.durationMs > 0) _durationMs = meta.durationMs;
      _hasError = !ok;
    });
  }

  void _onAudioEvent(NativeAudioEvent e) {
    if (!mounted) return;
    if (e.state == 'error') {
      setState(() {
        _hasError = true;
        _isPlaying = false;
      });
      return;
    }
    setState(() {
      if (!_isSeeking) _positionMs = e.positionMs;
      if (e.durationMs > 0) _durationMs = e.durationMs;
      _isPlaying = e.isPlaying;
    });
    if (e.completed && !_isLooping && widget.tracks.length > 1) {
      _nextTrack();
    }
  }

  void _togglePlayPause() {
    FyleHaptics.light();
    if (_isPlaying) {
      widget.nativeService.audioPause();
    } else {
      if (_durationMs > 0 && _positionMs >= _durationMs - 200) {
        widget.nativeService.audioSeek(0);
      }
      widget.nativeService.audioPlay();
    }
  }

  void _seekRelative(int deltaMs) {
    final target = (_positionMs + deltaMs).clamp(0, _durationMs);
    setState(() => _positionMs = target);
    widget.nativeService.audioSeek(target);
    FyleHaptics.selection();
  }

  void _prevTrack() {
    FyleHaptics.selection();
    if (widget.tracks.length <= 1) {
      widget.nativeService.audioSeek(0);
      return;
    }
    final prev = (_currentIndex - 1 + widget.tracks.length) % widget.tracks.length;
    _loadTrack(prev);
  }

  void _nextTrack() {
    FyleHaptics.selection();
    if (widget.tracks.length <= 1) return;
    final next = (_currentIndex + 1) % widget.tracks.length;
    _loadTrack(next);
  }

  void _toggleLoop() {
    _isLooping = !_isLooping;
    widget.nativeService.audioSetLooping(_isLooping);
    FyleHaptics.selection();
    setState(() {});
  }

  static String _fmtMs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 999999);
    final m = totalSec ~/ 60;
    final s = totalSec % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.fyle;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final art = _meta?.albumArt;
    final title = _meta?.title ?? _current.name;
    final artist = _meta?.artist ?? 'Unknown Artist';
    final maxSlider = _durationMs > 0 ? _durationMs.toDouble() : 1.0;
    final curSlider = _positionMs.toDouble().clamp(0.0, maxSlider);

    return Container(
      decoration: BoxDecoration(
        color: p.isDark ? const Color(0xFF101016) : p.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        border: Border(
          top: BorderSide(
            color: p.isDark ? Colors.white12 : p.border,
          ),
        ),
      ),
      padding: EdgeInsets.fromLTRB(24, 12, 24, bottomPad + 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 38,
            height: 4,
            decoration: BoxDecoration(
              color: p.surfaceHighlight,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 14),

          // Top bar (Open With + Share)
          Row(
            children: [
              Text(
                widget.tracks.length > 1
                    ? 'NOW PLAYING • ${_currentIndex + 1}/${widget.tracks.length}'
                    : 'NOW PLAYING',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.1,
                  color: p.textTertiary,
                ),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Share',
                icon: Icon(Icons.share_rounded, size: 20, color: p.textSecondary),
                onPressed: () => widget.nativeService.shareFiles([_current.path]),
              ),
              TextButton(
                onPressed: () => widget.nativeService.openFile(_current.path),
                child: const Text(
                  'Open With',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: FyleColors.purpleSolid,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Large rounded cover art card
          Container(
            width: 196,
            height: 196,
            decoration: BoxDecoration(
              gradient: art == null ? FyleColors.purpleGradient : null,
              borderRadius: BorderRadius.circular(28),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x407C5CFF),
                  blurRadius: 28,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: art != null
                  ? Image.memory(
                      art,
                      fit: BoxFit.cover,
                      gaplessPlayback: true,
                    )
                  : const Center(
                      child: Icon(
                        Icons.music_note_rounded,
                        color: Colors.white,
                        size: 84,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 22),

          // Title & artist metadata
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '$artist • ${FyleFormatters.formatBytes(_current.sizeBytes)}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
              color: p.textSecondary,
            ),
          ),

          if (_hasError) ...[
            const SizedBox(height: 10),
            const Text(
              'Unable to play this audio file natively',
              style: TextStyle(color: FyleColors.danger, fontSize: 12.5),
            ),
          ],

          const SizedBox(height: 16),

          // Interactive seek slider
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 4,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 7),
              activeTrackColor: FyleColors.purpleSolid,
              inactiveTrackColor: p.donutTrack,
              thumbColor: FyleColors.purpleSolid,
            ),
            child: Slider(
              value: curSlider,
              min: 0.0,
              max: maxSlider,
              onChangeStart: (_) => setState(() => _isSeeking = true),
              onChanged: (v) => setState(() => _positionMs = v.round()),
              onChangeEnd: (v) {
                setState(() => _isSeeking = false);
                widget.nativeService.audioSeek(v.round());
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  _fmtMs(_positionMs),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Text(
                  _fmtMs(_durationMs),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.textSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Tactile controls row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                tooltip: 'Loop',
                icon: Icon(
                  Icons.repeat_rounded,
                  color: _isLooping ? FyleColors.purpleSolid : p.textTertiary,
                ),
                onPressed: _toggleLoop,
              ),
              IconButton(
                tooltip: 'Previous',
                icon: Icon(
                  Icons.skip_previous_rounded,
                  size: 30,
                  color: p.textPrimary,
                ),
                onPressed: _prevTrack,
              ),
              IconButton(
                tooltip: 'Rewind 10s',
                icon: Icon(
                  Icons.replay_10_rounded,
                  size: 26,
                  color: p.textSecondary,
                ),
                onPressed: () => _seekRelative(-10000),
              ),
              PressableScale(
                hapticOnTap: true,
                pressedScale: 0.91,
                onTap: _togglePlayPause,
                child: Container(
                  width: 66,
                  height: 66,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: FyleColors.purpleGradient,
                    boxShadow: FyleColors.purpleFabShadow,
                  ),
                  child: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                    size: 36,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Forward 10s',
                icon: Icon(
                  Icons.forward_10_rounded,
                  size: 26,
                  color: p.textSecondary,
                ),
                onPressed: () => _seekRelative(10000),
              ),
              IconButton(
                tooltip: 'Next',
                icon: Icon(
                  Icons.skip_next_rounded,
                  size: 30,
                  color: p.textPrimary,
                ),
                onPressed: _nextTrack,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
