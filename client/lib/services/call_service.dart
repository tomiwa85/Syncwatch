import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class CallService {
  final IO.Socket socket;
  final String myId;
  Map<String, RTCPeerConnection> _peers = {};
  MediaStream? _localStream;
  List<String> _participants = [];

  // Callbacks
  Function(MediaStream, String)? onRemoteStream;
  Function(List<String>)? onParticipantsChanged;

  CallService({required this.socket, required this.myId});

  Future<void> initialize() async {
    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });
  }

  void dispose() {
    _localStream?.dispose();
    for (var peer in _peers.values) {
      peer.close();
    }
    _peers.clear();
    _participants.clear();
    _localStream = null;
    onParticipantsChanged?.call([]);
  }

  // Handle incoming signaling
  void setupListeners() {
    // When someone joins call, I (initiator) call them
    socket.on('user_joined_call', (userId) {
      _makeCall(userId);
    });

    socket.on('offer', (data) async {
      await _handleOffer(data['offer'], data['from']);
    });

    socket.on('answer', (data) async {
      await handleAnswerWithMessage(data['answer'], data['from']);
    });

    socket.on('ice_candidate', (data) async {
      await _handleCandidate(data['candidate'], data['from']);
    });
  }

  Future<void> joinCall(String roomId) async {
    // Broadcast I'm joining
    // Broadcast I'm joining
    socket.emit('join_call', roomId);
  }

  void leaveCall(String roomId) {
    socket.emit('leave_call', roomId); // Notify server/others
  }

  Future<void> _makeCall(String targetId) async {
    // If already connected/connecting, skip or close?
    // Simple mesh: create new PC for every target
    if (_peers.containsKey(targetId)) return;
    if (_localStream == null) return; // Safeguard: Don't call if not in call

    final pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });

    _peers[targetId] = pc;
    _addParticipant(targetId);

    pc.onIceCandidate = (candidate) {
      socket.emit('ice_candidate', {
        'candidate': candidate.toMap(),
        'to': targetId,
      });
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty && onRemoteStream != null) {
        onRemoteStream!(event.streams[0], targetId);
      }
    };

    // Handle PC state changes for cleanup
    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        _removeParticipant(targetId);
      }
    };

    _localStream?.getTracks().forEach((track) {
      pc.addTrack(track, _localStream!);
    });

    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);

    socket.emit('offer', {'offer': offer.toMap(), 'to': targetId});
  }

  void _addParticipant(String id) {
    if (!_participants.contains(id)) {
      _participants.add(id);
      onParticipantsChanged?.call(List.from(_participants));
    }
  }

  void _removeParticipant(String id) {
    if (_participants.contains(id)) {
      _participants.remove(id);
      _peers[id]?.close();
      _peers.remove(id);
      onParticipantsChanged?.call(List.from(_participants));
    }
  }

  Future<void> _handleOffer(
    Map<String, dynamic> offerMap,
    String fromId,
  ) async {
    // If we already have a connection, we might be renegotiating or it's a glare.
    // For simplicity, accept new offer.
    if (_localStream == null) return; // Safeguard

    final pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });

    _peers[fromId] = pc;
    _addParticipant(fromId);

    pc.onIceCandidate = (candidate) {
      socket.emit('ice_candidate', {
        'candidate': candidate.toMap(),
        'to': fromId,
      });
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty && onRemoteStream != null) {
        onRemoteStream!(event.streams[0], fromId);
      }
    };

    pc.onConnectionState = (state) {
      if (state == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateClosed ||
          state == RTCPeerConnectionState.RTCPeerConnectionStateDisconnected) {
        _removeParticipant(fromId);
      }
    };

    _localStream?.getTracks().forEach((track) {
      pc.addTrack(track, _localStream!);
    });

    await pc.setRemoteDescription(
      RTCSessionDescription(offerMap['sdp'], offerMap['type']),
    );

    final answer = await pc.createAnswer();
    await pc.setLocalDescription(answer);

    socket.emit('answer', {'answer': answer.toMap(), 'to': fromId});
  }

  // Re-write of setupListeners and handleAnswer/Candidate to include 'from'

  Future<void> handleAnswerWithMessage(
    Map<String, dynamic> answerMap,
    String fromId,
  ) async {
    final pc = _peers[fromId];
    if (pc != null) {
      await pc.setRemoteDescription(
        RTCSessionDescription(answerMap['sdp'], answerMap['type']),
      );
    }
  }

  Future<void> _handleCandidate(
    Map<String, dynamic> candidateMap,
    String fromId,
  ) async {
    final pc = _peers[fromId];
    if (pc != null) {
      await pc.addCandidate(
        RTCIceCandidate(
          candidateMap['candidate'],
          candidateMap['sdpMid'],
          candidateMap['sdpMLineIndex'],
        ),
      );
    }
  }
}
