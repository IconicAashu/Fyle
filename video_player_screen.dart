import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/services/native_platform_service.dart';
import '../../../domain/models/file_entry.dart';
import '../../core/theme/fyle_colors.dart';
import '../../core/utils/fyle_haptics.dart';

/// Full-screen AMOLED black Video Player backed by Android `MediaPlayer` +
/// Flutter `TextureRegistry.SurfaceTextureEntry` (zero third-party plugins).
class VideoPlayerScreen extends StatefulWidget {
  const VideoPlayerScreen({
    super.key,
    required this.entry,
    required this.nativeService,
  });

  final FileEntry entry;
  final NativePlatformService nativeService;

  @override
  State<VideoPlayerScreen> createState() => _VideoPlayerScreenState();
}

class _VideoPlayerScreenState extends State<VideoPlayerScreen>
    with WidgetsBindingObserver {
  static const List<double> _speeds = [0.5, 1.0, 1.25, 1.5, 2.0];

  StreamSubscription<NativeVideoEvent>? _eventSub;
  Timer? _hideControlsTimer;

  int? _textureId;
  bool _hasError = false;
  bool _isBuffering = true;
  bool _isPlaying = false;
  bool _isMuted = false;
  bool _isLandscape = false;
  bool _showControls = true;
  bool _isSeeking = false;
  int _positionMs = 0;
  int _durationMs = 0;
  int _videoWidth = 16;
  int _videoHeight = 9;
  int _speedIndex = 1; // 1.0x

  String? _seekFlashLabel;
  Timer? _seekFlashTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    _eventSub = widget.nativeService.videoEventStream.listen(_onVideoEvent);
    _openVideo();
  }

  Future<void> _openVideo() async {
    final id = await widget.nativeService.videoOpen(widget.entry.path);
    if (!mounted) return;
    if (id == null) {
      setState(() {
        _hasError = true;
        _isBuffering = false;
      });
      return;
    }
    setState(() => _textureId = id);
    _scheduleHideControls();
  }

  void _onVideoEvent(NativeVideoEvent e) {
    if (!mounted) return;
    if (e.state == 'error') {
      setState(() {
        _hasError = true;
        _isBuffering = false;
        _isPlaying = false;
      });
      return;
    }
    setState(() {
      if (!_isSeeking) _positionMs = e.positionMs;
      if (e.durationMs > 0) _durationMs = e.durationMs;
      if (e.videoWidth > 0 && e.videoHeight > 0) {
        _videoWidth = e.videoWidth;
        _videoHeight = e.videoHeight;
      }
      _isPlaying = e.isPlaying;
      _isBuffering = e.isBuffering || (e.state == 'buffering');
      if (e.completed) {
        _positionMs = _durationMs;
        _showControls = true;
        _hideControlsTimer?.cancel();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused && _isPlaying) {
      widget.nativeService.videoPause();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hideControlsTimer?.cancel();
    _seekFlashTimer?.cancel();
    _eventSub?.cancel();
    widget.nativeService.videoDispose();
    SystemChrome.setPreferredOrientations(const []);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    super.dispose();
  }

  void _scheduleHideControls() {
    _hideControlsTimer?.cancel();
    if (!_isPlaying) return;
    _hideControlsTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && _isPlaying && !_isSeeking) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() => _showControls = !_showControls);
    if (_showControls) _scheduleHideControls();
  }

  void _togglePlayPause() {
    FyleHaptics.light();
    if (_isPlaying) {
      widget.nativeService.videoPause();
      _hideControlsTimer?.cancel();
      setState(() => _showControls = true);
    } else {
      if (_durationMs > 0 && _positionMs >= _durationMs - 200) {
        widget.nativeService.videoSeek(0);
      }
      widget.nativeService.videoPlay();
      _scheduleHideControls();
    }
  }

  void _seekRelative(int deltaMs) {
    final target = (_positionMs + deltaMs).clamp(0, _durationMs);
    setState(() {
      _positionMs = target;
      _seekFlashLabel = deltaMs > 0 ? '+10s' : '-10s';
    });
    widget.nativeService.videoSeek(target);
    FyleHaptics.selection();
    _seekFlashTimer?.cancel();
    _seekFlashTimer = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _seekFlashLabel = null);
    });
  }

  void _cycleSpeed() {
    _speedIndex = (_speedIndex + 1) % _speeds.length;
    final next = _speeds[_speedIndex];
    widget.nativeService.videoSetSpeed(next);
    FyleHaptics.selection();
    setState(() {});
    _scheduleHideControls();
  }

  void _toggleMute() {
    _isMuted = !_isMuted;
    widget.nativeService.videoSetMute(_isMuted);
    FyleHaptics.selection();
    setState(() {});
    _scheduleHideControls();
  }

  void _toggleOrientation() {
    _isLandscape = !_isLandscape;
    FyleHaptics.selection();
    if (_isLandscape) {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    } else {
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
      ]);
    }
    setState(() {});
    _scheduleHideControls();
  }

  static String _fmtMs(int ms) {
    final totalSec = (ms / 1000).floor().clamp(0, 999999);
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    final s = totalSec % 60;
    final mm = m.toString().padLeft(2, '0');
    final ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    final bottomPad = MediaQuery.paddingOf(context).bottom;
    final aspect = (_videoWidth > 0 && _videoHeight > 0)
        ? (_videoWidth / _videoHeight)
        : (16 / 9);
    final sliderMax = _durationMs > 0 ? _durationMs.toDouble() : 1.0;
    final sliderVal = _positionMs.toDouble().clamp(0.0, sliderMax);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Hardware-accelerated native Texture
          Center(
            child: _hasError
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        color: Colors.white60,
                        size: 52,
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Unable to play this video format',
                        style: TextStyle(color: Colors.white70, fontSize: 15),
                      ),
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: FyleColors.purpleSolid,
                        ),
                        onPressed: () =>
                            widget.nativeService.openFile(widget.entry.path),
                        icon: const Icon(Icons.open_in_new_rounded, size: 18),
                        label: const Text('Open With'),
                      ),
                    ],
                  )
                : _textureId == null
                    ? const CircularProgressIndicator(
                        color: FyleColors.purpleSolid,
                        strokeWidth: 2.5,
                      )
                    : AspectRatio(
                        aspectRatio: aspect,
                        child: Texture(textureId: _textureId!),
                      ),
          ),

          // Full-screen tap + double-tap left/right ±10s gesture layer
          if (!_hasError)
            Positioned.fill(
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _toggleControls,
                      onDoubleTap: () => _seekRelative(-10000),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _toggleControls,
                      onDoubleTap: () => _seekRelative(10000),
                    ),
                  ),
                ],
              ),
            ),

          if (_isBuffering && !_hasError && _textureId != null)
            const Center(
              child: CircularProgressIndicator(
                color: Colors.white,
                strokeWidth: 2.5,
              ),
            ),

          if (_seekFlashLabel != null)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _seekFlashLabel!,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),

          // Top bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              ignoring: !_showControls,
              child: AnimatedOpacity(
                duration: const Duration(milliseconds: 180),
                opacity: _showControls ? 1.0 : 0.0,
                child: Container(
                  padding: EdgeInsets.fromLTRB(8, topPad + 8, 12, 16),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xCC000000), Color(0x00000000)],
                    ),
                  ),
                  child: Row(
                    children: [
                      IconButton(
                        icon: const Icon(
                          Icons.arrow_back_rounded,
                          color: Colors.white,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          widget.entry.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Share',
                        icon: const Icon(
                          Icons.share_rounded,
                          color: Colors.white,
                          size: 21,
                        ),
                        onPressed: () =>
                            widget.nativeService.shareFiles([widget.entry.path]),
                      ),
                      TextButton(
                        onPressed: () =>
                            widget.nativeService.openFile(widget.entry.path),
                        child: const Text(
                          'Open With',
                          style: TextStyle(
                            color: Color(0xFFB59CFF),
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Center Play/Pause overlay
          if (!_hasError && _textureId != null)
            Center(
              child: IgnorePointer(
                ignoring: !_showControls,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: _showControls ? 1.0 : 0.0,
                  child: GestureDetector(
                    onTap: _togglePlayPause,
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: FyleColors.purpleSolid.withValues(alpha: 0.88),
                        shape: BoxShape.circle,
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x66000000),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: Icon(
                        _isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Bottom controls bar
          if (!_hasError)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: IgnorePointer(
                ignoring: !_showControls,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: _showControls ? 1.0 : 0.0,
                  child: Container(
                    padding: EdgeInsets.fromLTRB(16, 18, 16, bottomPad + 14),
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [Color(0xD9000000), Color(0x00000000)],
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Text(
                              _fmtMs(_positionMs),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                            Expanded(
                              child: SliderTheme(
                                data: SliderTheme.of(context).copyWith(
                                  trackHeight: 3.5,
                                  thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: 7,
                                  ),
                                  activeTrackColor: FyleColors.purpleStart,
                                  inactiveTrackColor: Colors.white24,
                                  thumbColor: Colors.white,
                                ),
                                child: Slider(
                                  value: sliderVal,
                                  min: 0.0,
                                  max: sliderMax,
                                  onChangeStart: (_) {
                                    _hideControlsTimer?.cancel();
                                    setState(() => _isSeeking = true);
                                  },
                                  onChanged: (v) {
                                    setState(() => _positionMs = v.round());
                                  },
                                  onChangeEnd: (v) {
                                    setState(() => _isSeeking = false);
                                    widget.nativeService.videoSeek(v.round());
                                    _scheduleHideControls();
                                  },
                                ),
                              ),
                            ),
                            Text(
                              _fmtMs(_durationMs),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                fontFeatures: [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            GestureDetector(
                              onTap: _cycleSpeed,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 11,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '${_speeds[_speedIndex]}x',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                            const Spacer(),
                            IconButton(
                              tooltip: _isMuted ? 'Unmute' : 'Mute',
                              icon: Icon(
                                _isMuted
                                    ? Icons.volume_off_rounded
                                    : Icons.volume_up_rounded,
                                color: Colors.white,
                              ),
                              onPressed: _toggleMute,
                            ),
                            IconButton(
                              tooltip: 'Rotate',
                              icon: Icon(
                                _isLandscape
                                    ? Icons.screen_lock_portrait_rounded
                                    : Icons.screen_rotation_rounded,
                                color: Colors.white,
                              ),
                              onPressed: _toggleOrientation,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
