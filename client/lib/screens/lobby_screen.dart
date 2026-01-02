import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/room_provider.dart';
import 'player_screen.dart';

class LobbyScreen extends StatefulWidget {
  const LobbyScreen({super.key});

  @override
  State<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends State<LobbyScreen> {
  String? _selectedFilePath;

  Future<void> _pickFile() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['mp4', 'mkv', 'avi', 'mov', 'webm'],
    );

    if (result != null) {
      final path = result.files.single.path!;
      setState(() => _selectedFilePath = path);
      // Set file in provider -> triggers hash calc and update
      context.read<RoomProvider>().setFile(path);
    }
  }

  void _enterTheater() {
    if (_selectedFilePath == null) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(filePath: _selectedFilePath!),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<RoomProvider>();

    // Auto-pop if room is null (kicked or left)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (provider.roomId == null) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    });

    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Logic:
    // If I am host, I don't need to verify against myself, but my file sets the standard.
    // If I am guest, I check isFileSynced.
    // However, provider.isFileSynced checks hostFileHash == myFileHash.
    // If I am host, hostId == myId.

    final isHost = provider.hostId == provider.myId;
    bool readyToEnter = false;

    if (isHost) {
      // Host is ready if they have selected a file
      readyToEnter = _selectedFilePath != null;
    } else {
      // Guest is ready if synced
      readyToEnter = provider.isFileSynced;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Lobby"),
        backgroundColor: Colors.transparent,
      ),
      extendBodyBehindAppBar: true,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors:
                isDark
                    ? [
                      const Color(0xFF0F0C29),
                      const Color(0xFF302B63),
                      const Color(0xFF24243E),
                    ]
                    : [const Color(0xFFC2E9FB), const Color(0xFFA1C4FD)],
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 500),
                  padding: const EdgeInsets.all(32),
                  margin: const EdgeInsets.symmetric(horizontal: 20),
                  decoration: BoxDecoration(
                    color: theme.cardColor.withValues(
                      alpha: isDark ? 0.6 : 0.8,
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color:
                          isDark
                              ? Colors.white.withValues(alpha: 0.1)
                              : Colors.white,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.weekend_rounded,
                        size: 48,
                        color: theme.colorScheme.secondary,
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (provider.isLocked)
                            Padding(
                              padding: const EdgeInsets.only(right: 8.0),
                              child: Icon(
                                Icons.lock,
                                color:
                                    theme
                                        .colorScheme
                                        .error, // Or a visible color like Red/Orange
                                size: 28,
                              ),
                            ),
                          Text(
                            "Lobby: ${provider.roomId ?? '...'}",
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color:
                              provider.myId != null
                                  ? Colors.green.withValues(alpha: 0.2)
                                  : Colors.orange.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          provider.myId != null
                              ? "● Connected"
                              : "○ Connecting...",
                          style: TextStyle(
                            color:
                                provider.myId != null
                                    ? Colors.green
                                    : Colors.orange,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const Divider(height: 48),

                      // File Selection
                      _buildStepHeader(theme, "1", "Select Movie"),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _pickFile,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 20,
                          ),
                          side: BorderSide(
                            color: theme.colorScheme.primary.withValues(
                              alpha: 0.5,
                            ),
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                          backgroundColor: theme.colorScheme.primary.withValues(
                            alpha: 0.05,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.movie_creation_outlined,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(width: 12),
                            Flexible(
                              child: Text(
                                _selectedFilePath == null
                                    ? "Pick Video File"
                                    : _selectedFilePath!.split('\\').last,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                  color: theme.colorScheme.onSurface,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 32),

                      // Verification Status
                      if (_selectedFilePath != null) ...[
                        _buildStepHeader(theme, "2", "Verification"),
                        const SizedBox(height: 16),
                        _buildStatusIndicator(isHost, provider, theme),
                      ],

                      const SizedBox(height: 32),

                      // Member List
                      _buildStepHeader(theme, "3", "Room Members"),
                      const SizedBox(height: 16),
                      _buildMemberList(provider, theme),

                      const SizedBox(height: 48),

                      // Enter Button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: readyToEnter ? _enterTheater : null,
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Text(
                            "ENTER THEATER",
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            backgroundColor:
                                readyToEnter
                                    ? theme.colorScheme.primary
                                    : Colors.grey.withValues(alpha: 0.5),
                            foregroundColor: Colors.white,
                            elevation: readyToEnter ? 8 : 0,
                            shadowColor:
                                readyToEnter
                                    ? theme.colorScheme.primary.withValues(
                                      alpha: 0.5,
                                    )
                                    : null,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),

                      if (isHost) ...[
                        const SizedBox(height: 24),
                        TextButton.icon(
                          onPressed: () => _confirmDeleteRoom(provider),
                          icon: const Icon(
                            Icons.delete_forever,
                            color: Colors.red,
                          ),
                          label: const Text(
                            "Delete Room",
                            style: TextStyle(color: Colors.red),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.red.withValues(alpha: 0.1),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepHeader(ThemeData theme, String number, String text) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: theme.colorScheme.primary,
            shape: BoxShape.circle,
          ),
          child: Text(
            number,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          text,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    );
  }

  Widget _buildStatusIndicator(
    bool isHost,
    RoomProvider provider,
    ThemeData theme,
  ) {
    if (isHost) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.green.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.green),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: Colors.green),
            const SizedBox(width: 8),
            const Flexible(
              child: Text("You are the Host. Your file sets the room."),
            ),
          ],
        ),
      );
    }

    final isSynced = provider.isFileSynced;
    final statusText = provider.syncStatusText;
    final color = isSynced ? Colors.green : Colors.orange;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isSynced ? Icons.check_circle : Icons.warning, color: color),
          const SizedBox(width: 8),
          Flexible(child: Text(statusText)),
        ],
      ),
    );
  }

  Widget _buildMemberList(RoomProvider provider, ThemeData theme) {
    final members = provider.members;
    final amHost = provider.isAmHost;

    if (members.isEmpty) {
      return const Text("Loading members...");
    }

    return Container(
      constraints: const BoxConstraints(maxHeight: 200),
      decoration: BoxDecoration(
        color: theme.cardColor.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
      ),
      child: ListView.separated(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: members.length,
        separatorBuilder: (c, i) => const Divider(height: 1),
        itemBuilder: (context, index) {
          final member = members[index];
          final userId = member['userId'];
          final username = member['username'] ?? 'User';
          final isMe = userId == provider.myId;
          final isHost = userId == provider.hostId;

          return ListTile(
            leading: Icon(
              isHost ? Icons.stars_rounded : Icons.person,
              color: isHost ? Colors.amber : theme.iconTheme.color,
            ),
            title: Text(
              "$username${isMe ? ' (You)' : ''}",
              style: TextStyle(
                fontWeight: isMe ? FontWeight.bold : FontWeight.normal,
                fontSize: 14,
              ),
            ),
            trailing:
                amHost && !isMe
                    ? IconButton(
                      icon: const Icon(
                        Icons.remove_circle_outline,
                        color: Colors.red,
                      ),
                      onPressed: () => provider.kickUser(userId),
                      tooltip: "Kick User",
                    )
                    : null,
          );
        },
      ),
    );
  }

  void _confirmDeleteRoom(RoomProvider provider) {
    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Delete Room?"),
            content: const Text(
              "Are you sure you want to delete this room?\n\n"
              "This will kick all participants and remove the room permanently.",
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  provider.deleteRoom();
                  // The helper in build (addPostFrameCallback) will pop us when room becomes null
                },
                child: const Text(
                  "Delete",
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
    );
  }
}
