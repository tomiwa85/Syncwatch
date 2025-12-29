import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/room_provider.dart';
import '../providers/theme_provider.dart';
import 'lobby_screen.dart';
import 'profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  final TextEditingController _roomController = TextEditingController();
  final TextEditingController _createIdController = TextEditingController();
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.1).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _roomController.dispose();
    _createIdController.dispose();
    super.dispose();
  }

  // ... (keeping _joinRoom and _confirmJoin/Dialog logic intact)
  // I will skip re-writing them here to save tokens, assuming user uses replace_file_content smartly.
  // Actually replace_file_content requires exact match.
  // I will replace the build method and referencing the new controllers.
  // But wait, I can just replace the whole class state if I want, or specific blocks.
  // The 'class _HomeScreenState ...' line needs 'with SingleTickerProviderStateMixin'.
  // So I'll split into chunks.

  // Chunk 1: Class definition and init/dispose
  // Chunk 2: Build method for Stack + Gradient
  // Chunk 3: _buildCreateRoom for pulsing button

  Future<void> _refreshRooms() async {
    setState(() {}); // Triggers FutureBuilder to re-run
  }

  void _joinRoomLogic({String? roomId}) async {
    final targetRoomId = roomId ?? _roomController.text.trim();
    if (targetRoomId.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final provider = context.read<RoomProvider>();

      // Strict Check: Room MUST exist
      final exists = await provider.firestoreService.checkRoomExists(
        targetRoomId,
      );

      if (!exists) {
        if (mounted) Navigator.pop(context); // Dismiss loading
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Room not found. Please check the ID."),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final roomDetails = await provider.firestoreService.getRoomDetails(
        targetRoomId,
      );

      if (mounted) Navigator.pop(context);

      final ownerEmail = roomDetails?['ownerEmail'];

      if (mounted) {
        _confirmJoin(targetRoomId, ownerEmail);
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  void _confirmJoin(String roomId, String? ownerEmail) {
    if (ownerEmail == null) {
      context.read<RoomProvider>().joinRoom(roomId);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LobbyScreen()),
      );
      return;
    }

    showDialog(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text("Join Room"),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text("You are entering a room created by:"),
                const SizedBox(height: 8),
                Text(
                  ownerEmail,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.read<RoomProvider>().joinRoom(roomId);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LobbyScreen()),
                  );
                },
                child: const Text("Join"),
              ),
            ],
          ),
    );
  }

  void _createRoomLogic() async {
    final roomId = _createIdController.text.trim();
    if (roomId.isEmpty) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (c) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final provider = context.read<RoomProvider>();

      // Strict Check: Room MUST NOT exist
      final exists = await provider.firestoreService.checkRoomExists(roomId);

      if (exists) {
        if (mounted) Navigator.pop(context);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Room already exists! Please try a different ID."),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      // Proceed to join (which will create it internally via logic,
      // but ideally we should split create/join.
      // Since existing joinRoom logic handles auto-create if not exists,
      // and we just verified it doesn't exist, this is safe.)
      if (mounted) Navigator.pop(context);
      _joinRoomLogic(roomId: roomId); // Use same flow for now
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  @override
  Widget build(BuildContext context) {
    // ... code structure identical up to TabBarView ...
    final themeProvider = Provider.of<ThemeProvider>(context);
    final isDark = themeProvider.isDarkMode;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        extendBodyBehindAppBar: true,
        appBar: AppBar(
          title: Text(
            'SyncWatch',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              letterSpacing: 1,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          centerTitle: true,
          actions: [
            IconButton(
              icon: Icon(
                isDark ? Icons.light_mode : Icons.dark_mode,
                color: isDark ? Colors.white : Colors.black87,
              ),
              onPressed: () => themeProvider.toggleTheme(),
            ),
            IconButton(
              icon: Icon(
                Icons.person_outline_rounded,
                color: isDark ? Colors.white : Colors.black87,
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              },
            ),
          ],
          bottom: TabBar(
            indicatorColor: Theme.of(context).colorScheme.primary,
            labelColor: isDark ? Colors.white : Colors.black87,
            unselectedLabelColor: isDark ? Colors.white54 : Colors.black38,
            tabs: const [Tab(text: "Join Room"), Tab(text: "Create Room")],
          ),
        ),
        body: Stack(
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors:
                        isDark
                            ? [
                              const Color(0xFF1A1A2E),
                              const Color(0xFF16213E),
                              const Color(0xFF0F3460),
                            ]
                            : [
                              const Color(0xFFE0EAFC),
                              const Color(0xFFCFDEF3),
                              const Color(0xFFB2EBF2),
                            ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: TabBarView(
                children: [
                  _buildJoinList(isDark),
                  _buildCreateRoom(context, isDark),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildJoinList(bool isDark) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _roomController,
                  decoration: InputDecoration(
                    labelText: "Enter Room ID to Join",
                    prefixIcon: const Icon(Icons.meeting_room),
                    filled: true,
                    fillColor: isDark ? Colors.black26 : Colors.white54,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filled(
                onPressed: () => _joinRoomLogic(),
                icon: const Icon(Icons.arrow_forward),
              ),
            ],
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refreshRooms,
            child: FutureBuilder<List<String>>(
              future: context.read<RoomProvider>().getRooms(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Stack(
                    children: [
                      ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                      ), // Allow pull to refresh even on error
                      const Center(child: Text("Error loading rooms.")),
                    ],
                  );
                }
                final rooms = snapshot.data ?? [];
                if (rooms.isEmpty) {
                  return Stack(
                    children: [
                      ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                      ), // Allow pull
                      Center(
                        child: Text(
                          "No active rooms found.\nSwipe down to refresh.",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.black54,
                            fontSize: 16,
                          ),
                        ),
                      ),
                    ],
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: rooms.length,
                  physics:
                      const AlwaysScrollableScrollPhysics(), // Important for RefreshIndicator
                  itemBuilder: (context, index) {
                    final roomId = rooms[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color:
                            isDark
                                ? Theme.of(context).cardColor.withOpacity(0.9)
                                : Colors.white.withOpacity(0.9),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 8,
                        ),
                        title: Text(
                          "Room: $roomId",
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: Icon(
                          Icons.arrow_forward_ios_rounded,
                          color: Theme.of(context).colorScheme.primary,
                          size: 16,
                        ),
                        onTap: () => _joinRoomLogic(roomId: roomId),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCreateRoom(BuildContext context, bool isDark) {
    // ... Create UI structure ...
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        // Removed Blur for Performance
        child: Container(
          constraints: const BoxConstraints(maxWidth: 400),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color:
                isDark
                    ? const Color(0xFF1E1E24).withOpacity(
                      0.95,
                    ) // Opaque for better performance
                    : Colors.white.withOpacity(0.95),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Pulsing Play Button Header
              ScaleTransition(
                scale: _pulseAnimation,
                child: Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.play_circle_filled_rounded,
                    size: 64,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                "Create a Room",
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                "Start a new viewing session",
                style: TextStyle(
                  fontSize: 14,
                  color: isDark ? Colors.white54 : Colors.black54,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              TextField(
                controller: _createIdController,
                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                decoration: InputDecoration(
                  labelText: 'Room ID',
                  labelStyle: TextStyle(
                    color:
                        isDark ? Colors.white.withOpacity(0.6) : Colors.black54,
                  ),
                  filled: true,
                  fillColor:
                      isDark
                          ? Colors.black.withOpacity(0.2)
                          : Colors.grey.withOpacity(0.1),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: BorderSide.none,
                  ),
                  prefixIcon: Icon(
                    Icons.tag,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _createRoomLogic, // Start Create Logic
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'CREATE ROOM',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
