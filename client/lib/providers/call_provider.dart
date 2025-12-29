import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../services/socket_service.dart';
import '../services/call_service.dart';

class CallProvider with ChangeNotifier {
  final SocketService _socketService = SocketService();
  late final CallService _callService;

  bool _isSocketInited = false;
  bool _isInCall = false;

  bool get isInCall => _isInCall;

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

  void _initServices(String userId) {
    if (_isSocketInited) return;

    _socketService.initSocket();
    _callService = CallService(socket: _socketService.socket, myId: userId);
    _callService.setupListeners();
    _isSocketInited = true;

    notifyListeners();
  }

  Future<void> joinCall(String roomId) async {
    if (!_isSocketInited) return;
    await _callService.initialize();
    _callService.joinCall(roomId);
    _isInCall = true;
    notifyListeners();
  }

  void leaveCall() {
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
