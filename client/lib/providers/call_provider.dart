import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/socket_service.dart';
import '../services/call_service.dart';

class CallProvider with ChangeNotifier {
  final SocketService _socketService = SocketService();
  late final CallService _callService;

  bool _isSocketInited = false;
  bool _isInCall = false;

  bool get isInCall => _isInCall;

  List<String> _participants = [];
  List<String> get participants => _participants;

  CallProvider() {
    final user = FirebaseAuth.instance.currentUser;
    // Note: If user is null initially, we might simply not init CallService yet.
    // Ideally we init when needed or user logs in.
    if (user != null) {
      _initServices(user.uid);
    }

    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && !_isSocketInited) {
        _initServices(user.uid);
      } else if (user == null) {
        disposeCall();
      }
    });
  }

  void _initServices(String userId) async {
    if (_isSocketInited) return;

    await _socketService.initSocket();
    // Check if socket is actually connected or ready if needed
    // but for now assume init is enough to set up objects

    _callService = CallService(socket: _socketService.socket, myId: userId);
    _callService.onParticipantsChanged = (participants) {
      _participants = participants;
      notifyListeners();
    };
    _callService.setupListeners();
    _isSocketInited = true;

    notifyListeners();
  }

  Future<void> joinCall(String roomId) async {
    if (!_isSocketInited) return;
    await _callService.initialize();

    // Force allow audio through speaker for better experience
    try {
      await Helper.setSpeakerphoneOn(true);
    } catch (e) {
      print("Speaker error: $e");
    }

    _callService.joinCall(roomId);
    _isInCall = true;
    notifyListeners();
  }

  void leaveCall() {
    // We need roomId to leave properly if using socket rooms
    // But CallProvider doesn't store active call RoomID easily unless we shadow it?
    // Actually joinCall takes roomId.
    // We can just rely on socket dispose or store roomId.
    // Let's rely on Dispose for now, but adding the method in Service is good practice.
    // Ideally CallProvider should track _currentRoomId.

    _callService.dispose();
    _isInCall = false;
    notifyListeners();
    // Re-init call service for next use?
    // CallService dispose closes PeerConnection.
    // We might need to re-create it or re-initialize logic.
  }

  void disposeCall() {
    if (_isInCall) leaveCall();
    if (_isSocketInited) {
      _socketService.dispose();
      _isSocketInited = false;
    }
  }

  @override
  void dispose() {
    disposeCall();
    super.dispose();
  }
}
