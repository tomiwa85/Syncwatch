import 'package:firebase_auth/firebase_auth.dart';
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
  final TextEditingController _passwordController =
      TextEditingController(); // New
  bool _isPrivate = false; // Toggle state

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
    _roomController.dispose();
    _createIdController.dispose();
    _passwordController.dispose();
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

      // Check Password
      final roomPassword = roomDetails?['password'];
      if (roomPassword != null && roomPassword.toString().isNotEmpty) {
        if (mounted) {
          _promptPassword(
            targetRoomId,
            roomDetails?['ownerUsername'] ??
                roomDetails?['ownerEmail'], // Prefer username
            roomPassword,
          );
        }
        return;
      }

      final ownerName =
          roomDetails?['ownerUsername'] ?? roomDetails?['ownerEmail'];

      if (mounted) {
        _confirmJoin(targetRoomId, ownerName);
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  void _confirmJoin(String roomId, String? ownerName) {
    if (ownerName == null) {
      context.read<RoomProvider>().joinRoom(roomId);
      _roomController.clear(); // Clear input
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
                  ownerName,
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
                  _roomController.clear(); // Clear input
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

    final password = _isPrivate ? _passwordController.text.trim() : null;
    if (_isPrivate && (password == null || password.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Please enter a password for private room."),
        ),
      );
      return;
    }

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

      // Valid - Directly Join (which creates it in Provider/Service if logic is standard,
      // but we should ensure Provider logic creates it if not exists, which it does based on previous code).
      // Ideally, we should call a dedicated 'createRoom' if 'joinRoom' is auto-creating.
      // Referring to user instruction: "If it does NOT exist, call context.read<RoomProvider>().joinRoom(roomId) directly"
      if (mounted) Navigator.pop(context);

      // Create the room with explicit password
      final user = FirebaseAuth.instance.currentUser;
      final username = user?.displayName ?? 'Host';
      final email = user?.email;

      if (provider.myId == null) return;
      await provider.firestoreService.createRoom(
        roomId,
        provider.myId!,
        ownerEmail: email,
        ownerUsername: username,
        password: password,
      );

      // Directly join without confirmation dialog since we just created it
      context.read<RoomProvider>().joinRoom(roomId);
      _createIdController.clear(); // Clear input
      _passwordController.clear(); // Clear input
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LobbyScreen()),
      );
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    }
  }

  void _promptPassword(
    String roomId,
    String? ownerName,
    String correctPassword,
  ) {
    final passCtrl = TextEditingController();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder:
          (context) => AlertDialog(
            title: const Text("Enter Password"),
            content: TextField(
              controller: passCtrl,
              obscureText: true,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: "Room Password",
                border: OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () {
                  if (passCtrl.text.trim() == correctPassword) {
                    Navigator.pop(context);
                    _confirmJoin(roomId, ownerName);
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Incorrect password!"),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                },
                child: const Text("Unlock"),
              ),
            ],
          ),
    );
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
                              const Color(0xFF0F0C29), // Deep Purple/Black
                              const Color(0xFF302B63), // Rich Purple
                              const Color(0xFF24243E), // Deep Blueish
                            ]
                            : [
                              const Color(0xFFC2E9FB), // Vibrant Light Blue
                              const Color(0xFFA1C4FD), // Periwinkle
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
          padding: const EdgeInsets.all(16.0),
          child: Container(
            decoration: BoxDecoration(
              color:
                  isDark
                      ? Colors.black.withOpacity(0.3)
                      : Colors.white.withOpacity(0.8),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                Icon(
                  Icons.search_rounded,
                  color: isDark ? Colors.white54 : Colors.black45,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _roomController,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    decoration: InputDecoration(
                      hintText: "Enter Room ID to Join...",
                      hintStyle: TextStyle(
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.arrow_forward, color: Colors.white),
                    onPressed: () => _joinRoomLogic(),
                    constraints: const BoxConstraints(
                      minWidth: 40,
                      minHeight: 40,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder<List<Map<String, dynamic>>>(
            stream: context.read<RoomProvider>().getRoomsStream(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Text("Error loading rooms: ${snapshot.error}"),
                );
              }
              final rooms = snapshot.data ?? [];
              if (rooms.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.meeting_room_outlined,
                        size: 64,
                        color: isDark ? Colors.white24 : Colors.grey[300],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        "No active rooms found.",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: isDark ? Colors.white70 : Colors.black54,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: rooms.length,
                itemBuilder: (context, index) {
                  final room = rooms[index];
                  final roomId = room['roomId'];
                  final isLocked = room['isLocked'] ?? false;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(
                      color:
                          isDark
                              ? Colors.white.withOpacity(0.05)
                              : Colors.white.withOpacity(0.7),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color:
                            isDark
                                ? Colors.white.withOpacity(0.1)
                                : Colors.grey.withOpacity(0.2),
                      ),
                    ),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.primary.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          isLocked ? Icons.lock : Icons.tv,
                          color:
                              isLocked
                                  ? Colors.redAccent
                                  : Theme.of(context).colorScheme.primary,
                        ),
                      ),
                      title: Text(
                        roomId,
                        style: TextStyle(
                          color: isDark ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: Text(
                        isLocked ? "Password Protected" : "Public Room",
                        style: TextStyle(
                          color: isDark ? Colors.white54 : Colors.black54,
                          fontSize: 12,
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
                    ? const Color(0xFF1E1E24).withValues(
                      alpha: 0.95,
                    ) // Opaque for better performance
                    : Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.1),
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
                    ).colorScheme.primary.withValues(alpha: 0.2),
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
                        isDark
                            ? Colors.white.withValues(alpha: 0.6)
                            : Colors.black54,
                  ),
                  filled: true,
                  fillColor:
                      isDark
                          ? Colors.black.withValues(alpha: 0.2)
                          : Colors.grey.withValues(alpha: 0.1),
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
              const SizedBox(height: 16),

              // SECURITY OPTION
              Container(
                decoration: BoxDecoration(
                  color: isDark ? Colors.black12 : Colors.grey[100],
                  borderRadius: BorderRadius.circular(16),
                ),
                child: SwitchListTile(
                  title: Text(
                    "Private Room / Security",
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    "Require password to join",
                    style: TextStyle(
                      color: isDark ? Colors.white54 : Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                  value: _isPrivate,
                  activeColor: Theme.of(context).colorScheme.primary,
                  onChanged: (val) {
                    setState(() => _isPrivate = val);
                  },
                ),
              ),

              // PASSWORD FIELD (Animated)
              AnimatedCrossFade(
                firstChild: Container(),
                secondChild: Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: TextField(
                    controller: _passwordController,
                    obscureText: true,
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Set Password',
                      labelStyle: TextStyle(
                        color:
                            isDark
                                ? Colors.white.withValues(alpha: 0.6)
                                : Colors.black54,
                      ),
                      filled: true,
                      fillColor:
                          isDark
                              ? Colors.black.withValues(alpha: 0.2)
                              : Colors.grey.withValues(alpha: 0.1),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16),
                        borderSide: BorderSide.none,
                      ),
                      prefixIcon: Icon(
                        Icons.lock_outline,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
                crossFadeState:
                    _isPrivate
                        ? CrossFadeState.showSecond
                        : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 300),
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
