import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

class FirestoreSignalingService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final String currentUserId;
  StreamSubscription? _callSubscription;

  // Callbacks
  Function(MediaStream, String)? onRemoteStream;
  Function(RTCPeerConnectionState)? onConnectionState;
  Function(String, String)? onIncomingCall; // returns callId, callerName
  Function()? onCallEnded;

  Map<String, RTCPeerConnection> _peers = {};
  MediaStream? _localStream;

  FirestoreSignalingService({required this.currentUserId});

  Future<void> initializeLocalStream() async {
    if (_localStream != null) return;
    try {
      // Request Permissions first (requires permission_handler in yaml)
      /* 
         Note: Ideally this is done in UI, but for simplicity here:
         await Permission.microphone.request(); 
         We'll assume the user has granted it or the OS prompts.
      */

      _localStream = await navigator.mediaDevices.getUserMedia({
        'audio': {
          'echoCancellation': true,
          'noiseSuppression': true,
          'autoGainControl': true,
        },
        'video': false,
      });

      // Force Speakerphone
      // Helper.setSpeakerphoneOn(true); // Helper is from flutter_webrtc
      // But we need to check if it's mobile. On Windows this does nothing usually, but good for Android.
      try {
        await Helper.setSpeakerphoneOn(true);
      } catch (e) {
        print("Could not set speakerphone: $e");
      }
    } catch (e) {
      print("Error getting user media: $e");
    }
  }

  MediaStream? get localStream => _localStream;

  // --- Call Logic ---

  Future<String> createCall(String receiverId) async {
    await initializeLocalStream();

    final callDoc = _db.collection('calls').doc();
    final callId = callDoc.id;

    // Caller writes to 'callerCandidates', listens to 'calleeCandidates'
    final pc = await _createPeerConnection(callId, 'callerCandidates');
    _peers[callId] = pc;

    _localStream?.getTracks().forEach((track) {
      pc.addTrack(track, _localStream!);
    });

    final offer = await pc.createOffer();
    await pc.setLocalDescription(offer);

    await callDoc.set({
      'callerId': currentUserId,
      'receiverId': receiverId,
      'offer': offer.toMap(),
      'status': 'offering',
      'timestamp': FieldValue.serverTimestamp(),
    });

    // Subscribe to Answer
    _callSubscription = callDoc.snapshots().listen((snapshot) async {
      final data = snapshot.data();
      if (data == null) return;

      if (data['status'] == 'answered' && data['answer'] != null) {
        final answerMap = data['answer'] as Map<String, dynamic>;
        // Set remote desc if stable or have local offer
        if (pc.signalingState ==
            RTCSignalingState.RTCSignalingStateHaveLocalOffer) {
          await pc.setRemoteDescription(
            RTCSessionDescription(answerMap['sdp'], answerMap['type']),
          );
        }
      } else if (data['status'] == 'ended') {
        _cleanupCall(callId);
      }
    });

    _listenForIceCandidates(callDoc, pc, 'calleeCandidates');

    return callId;
  }

  Future<void> joinCall(String callId) async {
    await initializeLocalStream();

    final callDoc = _db.collection('calls').doc(callId);
    final snapshot = await callDoc.get();
    if (!snapshot.exists) return;

    final data = snapshot.data()!;
    final offerMap = data['offer'];

    // Callee writes to 'calleeCandidates', listens to 'callerCandidates'
    final pc = await _createPeerConnection(callId, 'calleeCandidates');
    _peers[callId] = pc;

    _localStream?.getTracks().forEach((track) {
      pc.addTrack(track, _localStream!);
    });

    await pc.setRemoteDescription(
      RTCSessionDescription(offerMap['sdp'], offerMap['type']),
    );

    final answer = await pc.createAnswer();
    await pc.setLocalDescription(answer);

    await callDoc.update({'answer': answer.toMap(), 'status': 'answered'});

    _listenForIceCandidates(callDoc, pc, 'callerCandidates');

    _callSubscription = callDoc.snapshots().listen((snap) {
      if (!snap.exists || snap.data()?['status'] == 'ended') {
        _cleanupCall(callId);
      }
    });
  }

  StreamSubscription? _incomingCallSub;
  void listenForIncomingCalls() {
    // Listen for calls offering to ME
    _incomingCallSub = _db
        .collection('calls')
        .where('receiverId', isEqualTo: currentUserId)
        .where('status', isEqualTo: 'offering')
        .snapshots() // removed limit(1) to catch new ones if first is ignored? keep it simple
        .listen((snapshot) {
          for (var change in snapshot.docChanges) {
            if (change.type == DocumentChangeType.added) {
              final doc = change.doc;
              onIncomingCall?.call(
                doc.id,
                doc.data()?['callerId'] ?? 'Unknown',
              );
            }
          }
        });
  }

  Future<void> hangUp(String callId) async {
    try {
      await _db.collection('calls').doc(callId).update({'status': 'ended'});
    } catch (e) {
      // ignore
    }
    _cleanupCall(callId);
  }

  // --- Helpers ---

  Future<RTCPeerConnection> _createPeerConnection(
    String callId,
    String localCandidateCollection,
  ) async {
    final pc = await createPeerConnection({
      'iceServers': [
        {'urls': 'stun:stun.l.google.com:19302'},
      ],
    });

    pc.onIceCandidate = (candidate) {
      _db
          .collection('calls')
          .doc(callId)
          .collection(localCandidateCollection)
          .add(candidate.toMap());
    };

    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        // Just notify about the first stream for now
        onRemoteStream?.call(event.streams[0], callId);
      }
    };

    pc.onConnectionState = (state) {
      onConnectionState?.call(state);
    };

    return pc;
  }

  void _listenForIceCandidates(
    DocumentReference callDoc,
    RTCPeerConnection pc,
    String remoteCandidateCollection,
  ) {
    callDoc.collection(remoteCandidateCollection).snapshots().listen((snap) {
      for (var change in snap.docChanges) {
        if (change.type == DocumentChangeType.added) {
          final data = change.doc.data();
          if (data != null) {
            pc.addCandidate(
              RTCIceCandidate(
                data['candidate'],
                data['sdpMid'],
                data['sdpMLineIndex'],
              ),
            );
          }
        }
      }
    });
  }

  void _cleanupCall(String callId) {
    _callSubscription?.cancel();
    _peers[callId]?.close();
    _peers.remove(callId);

    // Don't dispose local stream completely if we want to reuse it?
    // For now, let's keep it alive for simplicity or dispose?
    // Users usually expect mic to turn off.
    _localStream?.getTracks().forEach((t) => t.stop());
    _localStream?.dispose();
    _localStream = null;

    onCallEnded?.call();
  }

  void dispose() {
    _incomingCallSub?.cancel();
    _callSubscription?.cancel();
    _peers.values.forEach((pc) => pc.close());
    _localStream?.dispose();
  }
}
