import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/firestore_service.dart';
import '../utils/file_utils.dart';

class RoomProvider with ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  // User Properties
  User? get _currentUser => FirebaseAuth.instance.currentUser;

  String? get myId => _currentUser?.uid;
  String get myUsername => _currentUser?.displayName ?? "User";
  String? get myEmail => _currentUser?.email;

  String? _roomId;
  String? get roomId => _roomId;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  double _currentTime = 0.0;
  double get currentTime => _currentTime;

  String? _hostId;
  String? get hostId => _hostId;
  bool get isAmHost => _hostId != null && _hostId == myId;

  bool _isLocked = false;
  bool get isLocked => _isLocked;

  final List<Map<String, dynamic>> _messages = [];
  List<Map<String, dynamic>> get messages => _messages;

  // Members
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> get members => _members;

  // File Verification
  String? _hostFileName;
  int _hostFileDuration = 0;

  String? _myFileName;
  int _myFileDuration = 0;

  bool get isFileSynced {
    if (_hostId == null) return false;
    if (isAmHost) {
      return _myFileName != null;
    }

    // Guest Checks
    if (_hostFileName == null || _myFileName == null) return false;

    final nameMatch = _hostFileName == _myFileName;
    final durationDiff = (_hostFileDuration - _myFileDuration).abs();
    final durationMatch = durationDiff < 5;

    return nameMatch && durationMatch;
  }

  String get syncStatusText {
    if (_hostFileName == null) return "Waiting for Host...";
    if (_myFileName == null) return "Select a File";

    if (_hostFileName != _myFileName)
      return "Name Mismatch (Host: $_hostFileName)";

    final durationDiff = (_hostFileDuration - _myFileDuration).abs();
    if (durationDiff >= 5) return "Duration Mismatch (Diff: ${durationDiff}s)";

    return "Synced!";
  }

  // Stream Subscriptions
  StreamSubscription? _roomSub;
  StreamSubscription? _chatSub;
  StreamSubscription? _usersSub;

  FirestoreService get firestoreService => _firestoreService;

  RoomProvider();

  Future<void> joinRoom(String roomId) async {
    _roomId = roomId;
    notifyListeners();

    final safeId = myId;
    if (safeId == null) {
      print("Error: Attempted to join room without valid User ID");
      // Ideally show error to user via a callback or status state
      return;
    }

    try {
      await _firestoreService.joinRoom(
        roomId,
        safeId,
        username: myUsername,
        email: myEmail,
      );
    } catch (e) {
      print("Firestore Join Error: $e");
      // Could set an error string here to be shown in UI
      return;
    }

    // Subscribe to Room Updates
    _roomSub?.cancel();
    _roomSub = _firestoreService.roomStream(roomId).listen((snapshot) {
      if (!snapshot.exists) {
        _handleRoomDeleted();
        return;
      }
      final data = snapshot.data() as Map<String, dynamic>;

      _isPlaying = data['isPlaying'] ?? false;
      _currentTime = (data['currentTime'] as num?)?.toDouble() ?? 0.0;
      _hostId = data['hostId'];

      _hostFileName = data['fileName'];
      _hostFileDuration = (data['fileDuration'] as num?)?.toInt() ?? 0;

      final password = data['password'] as String?;
      _isLocked = password != null && password.isNotEmpty;
      print("DEBUG: Room locked? $_isLocked (Password: $password)");

      notifyListeners();
    });

    // Subscribe to Members
    _usersSub?.cancel();
    _usersSub = _firestoreService.roomUsersStream(roomId).listen((users) {
      _members = users;
      final amIMember = users.any((u) => u['userId'] == myId);
      if (!amIMember && _roomId != null) {
        leaveRoom();
      }
      notifyListeners();
    });

    // Subscribe to Chat
    _chatSub?.cancel();
    _chatSub = _firestoreService.messagesStream(roomId).listen((snapshot) {
      _messages.clear();
      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        _messages.add(data);
      }
      notifyListeners();
    });
  }

  void _handleRoomDeleted() {
    leaveRoom();
  }

  Future<void> setFile(String filePath) async {
    try {
      final details = await FileUtils.getVideoDetails(filePath);
      _myFileName = details['name'];
      _myFileDuration = details['duration'];

      if (isAmHost && _roomId != null) {
        _firestoreService.updateFileInfo(
          _roomId!,
          _myFileName!,
          _myFileDuration,
        );
      }

      notifyListeners();
    } catch (e) {
      print("Error getting file details: $e");
    }
  }

  void play(double time) {
    if (_roomId == null) return;
    _isPlaying = true;
    _currentTime = time;
    notifyListeners();
    _firestoreService.updatePlayback(_roomId!, true, time);
  }

  void pause(double time) {
    if (_roomId == null) return;
    _isPlaying = false;
    _currentTime = time;
    notifyListeners();
    _firestoreService.updatePlayback(_roomId!, false, time);
  }

  void seek(double time) {
    if (_roomId == null) return;
    _currentTime = time;
    notifyListeners();
    _firestoreService.updatePlayback(_roomId!, _isPlaying, time);
  }

  void sendMessage(String message) {
    if (_roomId == null) return;
    final safeId = myId;
    if (safeId == null) return;
    _firestoreService.sendMessage(_roomId!, safeId, message);
  }

  Future<void> kickUser(String userId) async {
    if (!isAmHost || _roomId == null) return;
    await _firestoreService.kickUser(_roomId!, userId);
  }

  Future<void> deleteRoom() async {
    if (_roomId == null || _roomId!.isEmpty) return;
    final idToDelete = _roomId!; // Capture locally

    // 1. Delete from Firestore (handling users/chat subcollections there)
    await _firestoreService.deleteRoom(idToDelete);

    // 2. Clean up local state (similar to leaveRoom but without migration logic)
    // We just need to reset everything. Calls to leaveRoom logic might try to update Firestore
    // on a deleted doc, which is fine (fails or does nothing), but cleaner to just reset.
    _clearLocalState();
  }

  void _clearLocalState() {
    _roomSub?.cancel();
    _chatSub?.cancel();
    _usersSub?.cancel();

    _roomId = null;
    _hostId = null;
    _isPlaying = false;
    _currentTime = 0;
    _messages.clear();
    _members.clear();

    _hostFileName = null;
    _hostFileDuration = 0;
    _myFileName = null;
    _myFileDuration = 0;

    notifyListeners();
  }

  Future<void> leaveRoom() async {
    if (_roomId != null && myId != null) {
      final roomId = _roomId!;

      // Host Migration / Delete Logic
      if (isAmHost) {
        final otherMembers =
            _members.where((u) => u['userId'] != myId).toList();

        if (otherMembers.isNotEmpty) {
          final nextHost = otherMembers.first['userId'];
          await _firestoreService.assignNewHost(roomId, nextHost);
        } else {
          // Persist the room, just remove the host so it can be reclaimed
          await _firestoreService.removeHost(roomId);
        }
      }

      await _firestoreService.leaveRoom(roomId, myId!);
    }

    _clearLocalState();
  }

  Future<List<Map<String, dynamic>>> getRooms() async {
    return _firestoreService.getActiveRooms();
  }

  Stream<List<Map<String, dynamic>>> getRoomsStream() {
    return _firestoreService.getActiveRoomsStream();
  }

  @override
  void dispose() {
    _roomSub?.cancel();
    _chatSub?.cancel();
    _usersSub?.cancel();
    super.dispose();
  }
}
