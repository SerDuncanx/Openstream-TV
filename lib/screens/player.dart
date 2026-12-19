import 'package:chewie/chewie.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../model/channel.dart';

class Player extends StatefulWidget {
  const Player({super.key, required this.channel});

  final Channel channel;

  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> {
  VideoPlayerController? _videoController;
  ChewieController? _chewieController;
  bool _loading = true;
  bool _wakeLockEnabled = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _initialisePlayer();
  }

  Future<void> _initialisePlayer() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _errorMessage = null;
      });
    }

    final controller = VideoPlayerController.networkUrl(Uri.parse(widget.channel.streamUrl));
    _videoController = controller;
    controller.addListener(_updateWakeLock);

    try {
      await controller.initialize();
      if (!mounted) {
        controller.removeListener(_updateWakeLock);
        await controller.dispose();
        return;
      }

      final chewie = ChewieController(
        videoPlayerController: controller,
        autoPlay: true,
        isLive: true,
        looping: false,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
      );

      setState(() {
        _chewieController = chewie;
        _loading = false;
      });
    } catch (_) {
      controller.removeListener(_updateWakeLock);
      await controller.dispose();
      if (!mounted) return;
      setState(() {
        _videoController = null;
        _loading = false;
        _errorMessage = 'This stream is unavailable. It may be offline or temporarily blocked by its provider.';
      });
    }
  }

  void _updateWakeLock() {
    final playing = _videoController?.value.isPlaying ?? false;
    if (playing == _wakeLockEnabled) return;
    _wakeLockEnabled = playing;
    if (playing) {
      WakelockPlus.enable();
    } else {
      WakelockPlus.disable();
    }
  }

  Future<void> _retry() async {
    _chewieController?.dispose();
    _chewieController = null;
    final oldController = _videoController;
    _videoController = null;
    if (oldController != null) {
      oldController.removeListener(_updateWakeLock);
      await oldController.dispose();
    }
    _wakeLockEnabled = false;
    await _initialisePlayer();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    _chewieController?.dispose();
    final controller = _videoController;
    if (controller != null) {
      controller.removeListener(_updateWakeLock);
      controller.dispose();
    }
    super.dispose();
  }

  KeyEventResult _handleTvRemoteKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;

    final key = event.logicalKey;
    final isPlayPause = key == LogicalKeyboardKey.mediaPlayPause;
    final isSelect = key == LogicalKeyboardKey.select ||
        key == LogicalKeyboardKey.enter;

    if (isPlayPause || isSelect) {
      final controller = _videoController;
      if (controller == null || !controller.value.isInitialized) {
        return KeyEventResult.ignored;
      }
      if (controller.value.isPlaying) {
        controller.pause();
      } else {
        controller.play();
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  Widget _buildVideo() {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: Color(0xFF46D7B2)),
            SizedBox(height: 14),
            Text('Connecting to stream...', style: TextStyle(color: Colors.white70)),
          ],
        ),
      );
    }

    if (_errorMessage != null || _chewieController == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.signal_wifi_connected_no_internet_4_rounded, color: Colors.white38, size: 44),
              const SizedBox(height: 14),
              const Text('Unable to play this channel', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              const SizedBox(height: 7),
              Text(_errorMessage ?? 'The stream could not be started.', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, height: 1.4)),
              const SizedBox(height: 18),
              FilledButton.icon(onPressed: _retry, icon: const Icon(Icons.refresh_rounded), label: const Text('Try again')),
            ],
          ),
        ),
      );
    }

    return Chewie(controller: _chewieController!);
  }

  Widget _channelDetails() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(color: Colors.white.withOpacity(0.08), borderRadius: BorderRadius.circular(13)),
            child: const Icon(Icons.live_tv_rounded, color: Color(0xFF46D7B2)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(widget.channel.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 4),
                const Text('LIVE STREAM', style: TextStyle(color: Color(0xFF46D7B2), fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w800)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final landscape = MediaQuery.orientationOf(context) == Orientation.landscape;
    return Focus(
      autofocus: true,
      onKeyEvent: _handleTvRemoteKey,
      child: Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        title: Text(widget.channel.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
      ),
      body: landscape
          ? Column(
              children: [
                Expanded(child: Center(child: AspectRatio(aspectRatio: 16 / 9, child: _buildVideo()))),
                Container(color: const Color(0xFF111827), child: _channelDetails()),
              ],
            )
          : SingleChildScrollView(
              child: Column(
                children: [
                  AspectRatio(aspectRatio: 16 / 9, child: _buildVideo()),
                  _channelDetails(),
                ],
              ),
            ),
      ),
    );
  }
}
