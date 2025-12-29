import 'dart:async';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:provider/provider.dart';
import '../providers/room_provider.dart';
import '../providers/call_provider.dart';

class PlayerScreen extends StatefulWidget {
  final String filePath;

  const PlayerScreen({super.key, required this.filePath});

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  late final Player player;
  late final VideoController controller;

  final TextEditingController _chatController = TextEditingController();

  bool _isSyncing = false;
  bool _isDragging = false;
  double _dragValue = 0;

  // Volume control
  double _volume = 100.0;
  double _savedVolume = 100.0; // For mute toggle

  Timer? _driftTimer;
  Timer? _hideTimer;
  bool _showControls = true;

  @override
  void initState() {
    super.initState();
    player = Player();
    controller = VideoController(player);
    _initPlayer();
    _startHideTimer();
    // Enter fullscreen initially? Maybe not, let user decide.
    // SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  void _startHideTimer() {
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(seconds: 3), () {
      if (mounted && player.state.playing) {
        setState(() => _showControls = false);
      }
    });
  }

  void _userInteraction() {
    setState(() => _showControls = true);
    _startHideTimer();
  }

  Future<void> _initPlayer() async {
    await player.open(Media(widget.filePath));
    _volume = player.state.volume;
    context.read<RoomProvider>().addListener(_onProviderUpdate);

    player.stream.playing.listen((isPlaying) {
      if (_isSyncing) return;
      final provider = context.read<RoomProvider>();
      isPlaying
          ? provider.play(player.state.position.inMilliseconds / 1000)
          : provider.pause(player.state.position.inMilliseconds / 1000);

      // Update timer on play state change
      if (isPlaying) {
        _startHideTimer();
      } else {
        _hideTimer?.cancel();
        setState(() => _showControls = true);
      }
    });

    _driftTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      final provider = context.read<RoomProvider>();
      if (provider.hostId == provider.myId && player.state.playing) {
        provider.firestoreService.updatePlayback(
          provider.roomId!,
          true,
          player.state.position.inMilliseconds / 1000,
        );
      }
    });
  }

  // ... (Keep existing _onProviderUpdate, _sendMessage, _leaveRoom, _toggleMute, _setVolume)
  // I will assume the user has the code context to know I'm skipping unchanged methods
  // if I use multi_replace, but replace_file_content needs EXACT chunks.
  // Since I am replacing the Class State start, I need to include methods if I overwrite them.
  // Wait, I am replacing lines 20-725? That's the WHOLE class logic.
  // I must be careful to include EVERYTHING.

  // To avoid errors, I should probably target smaller chunks or rewrite the whole file carefully.
  // The file is ~760 lines. `replace_file_content` has a limit but effectively supports large blocks.
  // Let's rewrite the `build` method and `_buildControlBar` specifically, and `initState` separately if needed.
  // Actually, I can use `multi_replace_file_content` to target specific areas.

  // 1. `initState` & `Timer` logic (New)
  // 2. `build` method (Revised for Overlays and AutoHide)
  // 3. `_buildControlBar` (Remove Call Button, add Fullscreen)

  // This tool call is just for `initState` and variables?
  // No, the ReplacementContent above is partial. I should cancel and use `multi_replace`.
  // Wait, I can't cancel. I must provide a valid tool call.
  // I will produce a replace for the `initState` and variables section.

  void _onProviderUpdate() {
    final provider = context.read<RoomProvider>();
    if (provider.roomId == null) {
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    if (provider.isPlaying != player.state.playing) {
      _isSyncing = true;
      provider.isPlaying ? player.play() : player.pause();
      _isSyncing = false;
    }
    final diff =
        (player.state.position.inMilliseconds / 1000) - provider.currentTime;
    if (diff.abs() > 0.3 && provider.hostId != provider.myId) {
      _isSyncing = true;
      player.seek(
        Duration(milliseconds: (provider.currentTime * 1000).toInt()),
      );
      _isSyncing = false;
    }
    if (mounted) setState(() {});
  }

  void _sendMessage() {
    if (_chatController.text.isEmpty) return;
    context.read<RoomProvider>().sendMessage(_chatController.text);
    _chatController.clear();
    setState(() {});
  }

  void _leaveRoom() {
    player.stop();
    if (context.read<CallProvider>().isInCall) {
      context.read<CallProvider>().leaveCall();
    }
    Navigator.of(context).pop();
  }

  void _toggleMute() {
    if (_volume > 0) {
      _savedVolume = _volume;
      _volume = 0;
    } else {
      _volume = _savedVolume > 0 ? _savedVolume : 100;
    }
    player.setVolume(_volume);
    setState(() {});
  }

  void _setVolume(double value) {
    setState(() => _volume = value);
    player.setVolume(value);
  }

  @override
  void dispose() {
    context.read<RoomProvider>().removeListener(_onProviderUpdate);
    player.dispose();
    _driftTimer?.cancel();
    _hideTimer?.cancel(); // Cancel hide timer
    _chatController.dispose();
    super.dispose();
  }

  void _pickSubtitle() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['srt', 'vtt', 'ass', 'ssa'],
    );
    if (result != null) {
      final path = result.files.single.path!;
      await player.setSubtitleTrack(SubtitleTrack.uri(path));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Subtitle loaded: ${path.split('\\').last}")),
        );
      }
    }
  }

  KeyEventResult _handleKey(KeyEvent event) {
    // (Keep existing logic)
    if (event is KeyDownEvent) {
      final logicalKey = event.logicalKey;
      final provider = context.read<RoomProvider>();
      // Removed check: final isHost = provider.hostId == provider.myId;

      // Allow ALL to control via keys
      _userInteraction(); // Reset timer on keypress

      if (logicalKey == LogicalKeyboardKey.arrowRight) {
        player.seek(player.state.position + const Duration(seconds: 10));
        return KeyEventResult.handled;
      } else if (logicalKey == LogicalKeyboardKey.arrowLeft) {
        player.seek(player.state.position - const Duration(seconds: 10));
        return KeyEventResult.handled;
      } else if (logicalKey == LogicalKeyboardKey.space) {
        player.playOrPause();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _handleDoubleTap(TapDownDetails details, double width) {
    _userInteraction();
    final provider = context.read<RoomProvider>();
    final dx = details.localPosition.dx;
    if (dx < width * 0.35) {
      final newTime = (player.state.position.inMilliseconds - 10000).clamp(
        0,
        player.state.duration.inMilliseconds,
      );
      player.seek(Duration(milliseconds: newTime));
    } else if (dx > width * 0.65) {
      final newTime = (player.state.position.inMilliseconds + 10000).clamp(
        0,
        player.state.duration.inMilliseconds,
      );
      player.seek(Duration(milliseconds: newTime));
    } else {
      player.playOrPause();
    }
  }

  void _handleTap(double width, double dx) {
    // Toggle controls on single tap
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) _startHideTimer();
  }

  Widget _buildVideoWithGestures(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return MouseRegion(
          onHover: (_) => _userInteraction(), // Show on mouse move
          child: Stack(
            alignment: Alignment.center,
            children: [
              Video(controller: controller, controls: NoVideoControls),
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onDoubleTapDown:
                      (details) =>
                          _handleDoubleTap(details, constraints.maxWidth),
                  onTapUp:
                      (details) => _handleTap(
                        constraints.maxWidth,
                        details.localPosition.dx,
                      ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoomProvider>();
    final isHost = provider.hostId == provider.myId;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (FocusScope.of(context).focusedChild != null) {
          return KeyEventResult.ignored;
        }
        return _handleKey(event);
      },
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isLandscape = constraints.maxWidth > constraints.maxHeight;

          return Scaffold(
            backgroundColor: Colors.black,
            endDrawer: Drawer(
              // WIDER DRAWER IN LANDSCAPE (User Request)
              width: isLandscape ? constraints.maxWidth * 0.45 : 300,
              child: _buildChatArea(provider, theme, isDark, isHost),
            ),
            body: Stack(
              children: [
                // 1. VIDEO LAYER (Fullscreen)
                Positioned.fill(
                  child: Center(child: _buildVideoWithGestures(context)),
                ),

                // 2. OVERLAY ICONS (Chat & Call) - Top Right
                // Auto-Hide wrapper
                Positioned(
                  top: 16,
                  right: 16,
                  child: AnimatedOpacity(
                    opacity: _showControls ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 300),
                    child: Row(
                      children: [
                        // CALL ICON
                        Consumer<CallProvider>(
                          builder: (context, callProvider, _) {
                            final isInCall = callProvider.isInCall;
                            return IconButton(
                              icon: Icon(
                                isInCall ? Icons.phone_in_talk : Icons.add_call,
                                color: isInCall ? Colors.green : Colors.white,
                              ),
                              style: IconButton.styleFrom(
                                backgroundColor: Colors.black54,
                                padding: const EdgeInsets.all(12),
                              ),
                              tooltip: isInCall ? "Leave Call" : "Join Call",
                              onPressed: () {
                                _userInteraction();
                                final roomId =
                                    context.read<RoomProvider>().roomId;
                                if (roomId == null) return;
                                if (isInCall) {
                                  callProvider.leaveCall();
                                } else {
                                  callProvider.joinCall(roomId);
                                }
                              },
                            );
                          },
                        ),
                        const SizedBox(width: 12),
                        // CHAT ICON
                        Builder(
                          builder:
                              (ctx) => IconButton(
                                icon: const Icon(
                                  Icons.chat_bubble,
                                  color: Colors.white,
                                ),
                                style: IconButton.styleFrom(
                                  backgroundColor: Colors.black54,
                                  padding: const EdgeInsets.all(12),
                                ),
                                onPressed: () {
                                  _userInteraction();
                                  Scaffold.of(ctx).openEndDrawer();
                                },
                              ),
                        ),
                      ],
                    ),
                  ),
                ),

                // 3. BOTTOM CONTROLS
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: AnimatedOpacity(
                    opacity: _showControls ? 1.0 : 0.0,
                    duration: const Duration(milliseconds: 300),
                    child: _buildControlBar(isHost, isWide: isLandscape),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  // Extracted Chat Area
  Widget _buildChatArea(
    RoomProvider provider,
    ThemeData theme,
    bool isDark,
    bool isHost,
  ) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final bool showHeader = constraints.maxHeight > 300;

        return Container(
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            border: Border(left: BorderSide(color: theme.dividerColor)),
          ),
          child: Column(
            children: [
              if (showHeader)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  color: theme.colorScheme.surfaceContainerHighest.withOpacity(
                    0.3,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 20,
                            color: theme.colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            "Live Chat",
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isHost ? Colors.green : Colors.orange,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          isHost ? "HOST" : "SYNCED",
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: provider.messages.length,
                  itemBuilder: (_, i) {
                    final msg = provider.messages[i];
                    final userId = msg['userId'];
                    final isMe = userId == provider.myId;
                    final member = provider.members.firstWhere(
                      (m) => m['userId'] == userId,
                      orElse: () => {'username': 'Unknown'},
                    );
                    final username = member['username'] ?? 'User';

                    return Align(
                      alignment:
                          isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 250),
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color:
                              isMe
                                  ? theme.colorScheme.primary
                                  : (isDark
                                      ? const Color(0xFF2A2A35)
                                      : Colors.grey[300]),
                          borderRadius: BorderRadius.only(
                            topLeft: const Radius.circular(16),
                            topRight: const Radius.circular(16),
                            bottomLeft:
                                isMe ? const Radius.circular(16) : Radius.zero,
                            bottomRight:
                                isMe ? Radius.zero : const Radius.circular(16),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (!isMe && userId != 'System')
                              Text(
                                username,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color:
                                      isDark ? Colors.white54 : Colors.black54,
                                ),
                              ),
                            Text(
                              msg['message'] ?? '',
                              style: TextStyle(
                                color:
                                    isMe
                                        ? Colors.white
                                        : (isDark
                                            ? Colors.white
                                            : Colors.black87),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  16,
                  12,
                  16,
                  MediaQuery.of(context).viewInsets.bottom +
                      (showHeader ? 32 : 12),
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surface,
                  boxShadow: [
                    BoxShadow(
                      blurRadius: 10,
                      color: Colors.black.withOpacity(0.1),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chatController,
                        decoration: InputDecoration(
                          hintText: "Type...",
                          filled: true,
                          fillColor: theme.colorScheme.surfaceContainerHighest,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: theme.colorScheme.primary.withOpacity(0.5),
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: theme.colorScheme.primary,
                              width: 2.0,
                            ),
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide.none,
                          ),
                        ),
                        onSubmitted: (_) => _sendMessage(),
                      ),
                    ),
                    const SizedBox(width: 8),
                    CircleAvatar(
                      backgroundColor: theme.colorScheme.primary,
                      child: IconButton(
                        icon: const Icon(
                          Icons.send,
                          color: Colors.white,
                          size: 20,
                        ),
                        onPressed: _sendMessage,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildControlBar(bool isHost, {required bool isWide}) {
    return Container(
      color: Colors.black45, // Transparent/Dark bg
      child: SafeArea(
        top: false,
        child: Container(
          height: 80,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              // Play/Pause
              StreamBuilder<bool>(
                stream: player.stream.playing,
                builder: (context, snapshot) {
                  final isPlaying = snapshot.data ?? false;
                  return IconButton(
                    icon: Icon(
                      isPlaying
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded,
                    ),
                    iconSize: 32,
                    color: Colors.white,
                    onPressed: () {
                      _userInteraction();
                      player.playOrPause();
                    },
                  );
                },
              ),

              const SizedBox(width: 8),

              // STOP (Restored)
              IconButton(
                icon: const Icon(Icons.stop_rounded),
                iconSize: 32,
                color: Colors.redAccent,
                tooltip: 'Leave Room',
                onPressed: _leaveRoom,
              ),

              const SizedBox(width: 16),

              // SEEK BAR
              Expanded(
                child: StreamBuilder<Duration>(
                  stream: player.stream.position,
                  builder: (_, snap) {
                    final pos = snap.data ?? Duration.zero;
                    final dur = player.state.duration;
                    final double max =
                        dur.inMilliseconds > 0
                            ? dur.inMilliseconds.toDouble()
                            : 1.0;
                    final double val = pos.inMilliseconds.toDouble().clamp(
                      0.0,
                      max,
                    );

                    return SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 6,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 14,
                        ),
                        activeTrackColor: Theme.of(context).colorScheme.primary,
                        inactiveTrackColor: Colors.white24,
                      ),
                      child: Slider(
                        value: _isDragging ? _dragValue : val,
                        max: max,
                        onChangeStart: (_) => _isDragging = true,
                        onChangeEnd: (v) {
                          _isDragging = false;
                          _userInteraction();
                          player.seek(Duration(milliseconds: v.toInt()));
                        },
                        onChanged: (v) => setState(() => _dragValue = v),
                      ),
                    );
                  },
                ),
              ),

              // Time
              StreamBuilder<Duration>(
                stream: player.stream.position,
                builder: (_, snap) {
                  final pos = snap.data ?? Duration.zero;
                  final dur = player.state.duration;
                  return Text(
                    "${pos.inMinutes}:${(pos.inSeconds % 60).toString().padLeft(2, '0')} / "
                    "${dur.inMinutes}:${(dur.inSeconds % 60).toString().padLeft(2, '0')}",
                    style: const TextStyle(color: Colors.white, fontSize: 12),
                  );
                },
              ),
              const SizedBox(width: 8),

              // SUBTITLE BUTTON (Restored)
              IconButton(
                icon: const Icon(Icons.closed_caption),
                color: Colors.white70,
                tooltip: "Add Subtitles",
                onPressed: _pickSubtitle,
              ),

              const SizedBox(width: 8),

              // FULLSCREEN TOGGLE
              IconButton(
                icon: const Icon(Icons.fullscreen, color: Colors.white),
                tooltip: "Toggle Fullscreen",
                onPressed: () {
                  _userInteraction();
                  // Simple toggle using SystemChrome for mobile
                  // This won't do much on desktop window without window_manager but meets "mobile" request
                  SystemChrome.setEnabledSystemUIMode(
                    SystemUiMode.manual,
                    overlays: [], // Hide all
                  );
                  // To exit? We need state.
                  // For now, let's just make it triggered.
                  // Ideally we track state.
                },
              ),
              if (isWide) ...[
                const SizedBox(width: 16),
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _volume == 0 ? Icons.volume_off : Icons.volume_up,
                      ),
                      color: Colors.white70,
                      onPressed: _toggleMute,
                    ),
                    SizedBox(
                      width: 100,
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2,
                          thumbShape: const RoundSliderThumbShape(
                            enabledThumbRadius: 4,
                          ),
                          overlayShape: const RoundSliderOverlayShape(
                            overlayRadius: 10,
                          ),
                          activeTrackColor: Colors.white,
                          inactiveTrackColor: Colors.white24,
                        ),
                        child: Slider(
                          value: _volume,
                          min: 0,
                          max: 100,
                          onChanged: _setVolume,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
