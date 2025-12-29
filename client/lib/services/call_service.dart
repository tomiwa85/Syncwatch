import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

class CallService {
  final IO.Socket socket;
  final String myId;
  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;

  // Callback for remote stream to update UI/Audio
  Function(MediaStream)? onRemoteStream;

  CallService({required this.socket, required this.myId});

  Future<void> initialize() async {
    _localStream = await navigator.mediaDevices.getUserMedia({
      'audio': true,
      'video': false,
    });
  }

  void dispose() {
    _localStream?.dispose();
    _peerConnection?.close();
    _localStream = null;
    _peerConnection = null;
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
      await _handleAnswer(data['answer']);
    });

    socket.on('ice_candidate', (data) async {
      await _handleCandidate(data['candidate']);
    });
  }

  Future<void> joinCall(String roomId) async {
    // Broadcast I'm joining
    socket.emit('join_call', roomId);
  }

  Future<void> _makeCall(String targetId) async {
    _peerConnection = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });

    _peerConnection!.onIceCandidate = (candidate) {
      socket.emit('ice_candidate', {
        'candidate': candidate.toMap(),
        'to': targetId,
      });
    };

    _peerConnection!.onTrack = (event) {
      if (event.streams.isNotEmpty && onRemoteStream != null) {
        onRemoteStream!(event.streams[0]);
      }
    };

    _localStream?.getTracks().forEach((track) {
      _peerConnection!.addTrack(track, _localStream!);
    });

    final offer = await _peerConnection!.createOffer();
    await _peerConnection!.setLocalDescription(offer);

    socket.emit('offer', {'offer': offer.toMap(), 'to': targetId});
  }

  Future<void> _handleOffer(
    Map<String, dynamic> offerMap,
    String fromId,
  ) async {
    _peerConnection = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });

    _peerConnection!.onIceCandidate = (candidate) {
      socket.emit('ice_candidate', {
        'candidate': candidate.toMap(),
        'to': fromId,
      });
    };

    _peerConnection!.onTrack = (event) {
      if (event.streams.isNotEmpty && onRemoteStream != null) {
        onRemoteStream!(event.streams[0]);
      }
    };

    _localStream?.getTracks().forEach((track) {
      _peerConnection!.addTrack(track, _localStream!);
    });

    await _peerConnection!.setRemoteDescription(
      RTCSessionDescription(offerMap['sdp'], offerMap['type']),
    );

    final answer = await _peerConnection!.createAnswer();
    await _peerConnection!.setLocalDescription(answer);

    socket.emit('answer', {'answer': answer.toMap(), 'to': fromId});
  }

  Future<void> _handleAnswer(Map<String, dynamic> answerMap) async {
    if (_peerConnection != null) {
      await _peerConnection!.setRemoteDescription(
        RTCSessionDescription(answerMap['sdp'], answerMap['type']),
      );
    }
  }

  Future<void> _handleCandidate(Map<String, dynamic> candidateMap) async {
    if (_peerConnection != null) {
      await _peerConnection!.addCandidate(
        RTCIceCandidate(
          candidateMap['candidate'],
          candidateMap['sdpMid'],
          candidateMap['sdpMLineIndex'],
        ),
      );
    }
  }
}
