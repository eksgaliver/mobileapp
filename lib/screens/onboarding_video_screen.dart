import 'package:android_intent_plus/android_intent.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, defaultTargetPlatform, TargetPlatform;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../core/onboarding_service.dart';
import '../core/theme.dart';
import '../widgets/chrome.dart';

/// Pemutar video edukasi onboarding.
///
/// URL presigned diambil saat layar dibuka (`/onboarding/contents/:id/video`
/// dengan `Accept: application/json`), jadi tautan bucket tidak disimpan.
class OnboardingVideoScreen extends StatefulWidget {
  const OnboardingVideoScreen({
    super.key,
    required this.contentId,
    required this.title,
  });

  final String contentId;
  final String title;

  @override
  State<OnboardingVideoScreen> createState() => _OnboardingVideoScreenState();
}

class _OnboardingVideoScreenState extends State<OnboardingVideoScreen> {
  VideoPlayerController? _controller;
  String? _url;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    // Buang controller lama supaya "Coba lagi" benar-benar memulai ulang.
    final VideoPlayerController? previous = _controller;
    _controller = null;
    await previous?.dispose();

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final String? url = await OnboardingService.instance.videoUrl(
        widget.contentId,
      );
      if (url == null) {
        if (!mounted) return;
        setState(() {
          _loading = false;
          _error = 'Video belum tersedia untuk materi ini. Hubungi HRD.';
        });
        return;
      }
      _url = url;

      final VideoPlayerController controller = VideoPlayerController.networkUrl(
        Uri.parse(url),
      );
      try {
        await controller.initialize().timeout(const Duration(seconds: 30));
      } catch (_) {
        // Satu percobaan ulang otomatis untuk gangguan jaringan singkat.
        await controller.dispose();
        final VideoPlayerController retry = VideoPlayerController.networkUrl(
          Uri.parse(url),
        );
        await retry.initialize().timeout(const Duration(seconds: 30));
        if (!mounted) {
          await retry.dispose();
          return;
        }
        retry.addListener(() => _watchPlaybackError(retry));
        await retry.play();
        setState(() {
          _controller = retry;
          _loading = false;
        });
        return;
      }
      if (!mounted) {
        await controller.dispose();
        return;
      }
      controller.addListener(() => _watchPlaybackError(controller));
      await controller.play();
      setState(() {
        _controller = controller;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = onboardingErrorMessage(error);
      });
    }
  }

  /// Hentikan pemutaran yang error di tengah jalan (mis. tautan kedaluwarsa).
  void _watchPlaybackError(VideoPlayerController controller) {
    if (!mounted || !controller.value.hasError) return;
    final String message =
        controller.value.errorDescription ?? 'Pemutaran video terhenti.';
    if (_error == message) return;
    setState(() => _error = message);
  }

  /// Buka tautan video di browser/pemutar bawaan HP sebagai jalur cadangan.
  Future<void> _openExternal() async {
    final String? url = _url;
    if (url == null) return;
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await AndroidIntent(
        action: 'action_view',
        data: url,
        type: 'video/*',
      ).launch();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Tidak bisa membuka pemutar: $error')),
      );
    }
  }

  void _togglePlayback(VideoPlayerController controller) {
    if (controller.value.isPlaying) {
      controller.pause();
    } else {
      controller.play();
    }
  }

  void _replay(VideoPlayerController controller) {
    controller.seekTo(Duration.zero);
    controller.play();
  }

  static String _clock(Duration value) {
    final String minutes = value.inMinutes
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    final String seconds = value.inSeconds
        .remainder(60)
        .toString()
        .padLeft(2, '0');
    return value.inHours > 0
        ? '${value.inHours}:$minutes:$seconds'
        : '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StarsPalette.voidBlack,
      body: StarsBackground(
        child: SafeArea(
          bottom: false,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 32),
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            children: <Widget>[
              Row(
                children: <Widget>[
                  GhostIconButton(
                    icon: Icons.arrow_back_rounded,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text('VIDEO EDUKASI', style: StarsText.overline),
                        const SizedBox(height: 6),
                        Text(
                          widget.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: StarsText.display.copyWith(fontSize: 22),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (_loading)
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.symmetric(vertical: 60),
                  child: const Center(child: CircularProgressIndicator()),
                )
              else if (_error != null)
                StarsCard(
                  radius: 18,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const Icon(
                            Icons.cloud_off_rounded,
                            size: 18,
                            color: StarsPalette.absent,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Video tidak dapat diputar',
                            style: StarsText.title.copyWith(fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: StarsText.body.copyWith(
                          fontSize: 12,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          OutlinedButton.icon(
                            onPressed: _load,
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Coba lagi'),
                          ),
                          if (_url != null &&
                              !kIsWeb &&
                              defaultTargetPlatform == TargetPlatform.android)
                            FilledButton.icon(
                              onPressed: _openExternal,
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 16,
                              ),
                              label: const Text('Buka di pemutar lain'),
                            ),
                        ],
                      ),
                    ],
                  ),
                )
              else if (_controller != null)
                _PlayerCard(
                  controller: _controller!,
                  onToggle: _togglePlayback,
                  onReplay: _replay,
                ),
              const SizedBox(height: 14),
              Text(
                'Video diputar dari server ERP. Bila gambar tidak muncul, '
                'periksa koneksi lalu tekan Coba lagi.',
                style: StarsText.label.copyWith(
                  fontSize: 10.5,
                  height: 1.5,
                  color: StarsPalette.inkFaint,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerCard extends StatelessWidget {
  const _PlayerCard({
    required this.controller,
    required this.onToggle,
    required this.onReplay,
  });

  final VideoPlayerController controller;
  final void Function(VideoPlayerController controller) onToggle;
  final void Function(VideoPlayerController controller) onReplay;

  @override
  Widget build(BuildContext context) {
    return StarsCard(
      radius: 18,
      padding: const EdgeInsets.all(10),
      child: Column(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: AspectRatio(
              aspectRatio: controller.value.aspectRatio > 0
                  ? controller.value.aspectRatio
                  : 16 / 9,
              child: VideoPlayer(controller),
            ),
          ),
          const SizedBox(height: 8),
          VideoProgressIndicator(
            controller,
            allowScrubbing: true,
            padding: const EdgeInsets.symmetric(vertical: 6),
            colors: const VideoProgressColors(
              playedColor: StarsPalette.primary,
              bufferedColor: StarsPalette.borderStrong,
              backgroundColor: StarsPalette.border,
            ),
          ),
          ValueListenableBuilder<VideoPlayerValue>(
            valueListenable: controller,
            builder: (BuildContext context, VideoPlayerValue value, _) {
              final Duration position = value.position;
              final Duration duration = value.duration;
              return Row(
                children: <Widget>[
                  IconButton(
                    tooltip: value.isPlaying ? 'Jeda' : 'Putar',
                    onPressed: () => onToggle(controller),
                    icon: Icon(
                      value.isPlaying
                          ? Icons.pause_circle_filled_rounded
                          : Icons.play_circle_fill_rounded,
                      size: 32,
                      color: StarsPalette.primary,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Putar ulang',
                    onPressed: () => onReplay(controller),
                    icon: const Icon(
                      Icons.replay_rounded,
                      size: 22,
                      color: StarsPalette.inkMuted,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '${_OnboardingVideoScreenState._clock(position)} / '
                    '${_OnboardingVideoScreenState._clock(duration)}',
                    style: StarsText.label.copyWith(
                      fontSize: 10.5,
                      color: StarsPalette.inkMuted,
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
