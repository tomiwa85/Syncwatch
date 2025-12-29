import 'package:cloud_firestore/cloud_firestore.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Create Room with Ownership
  Future<void> createRoom(
    String roomId,
    String hostId, {
    String? ownerEmail,
    String? ownerUsername,
  }) async {
    await _firestore.collection('rooms').doc(roomId).set({
      'roomId': roomId,
      'hostId': hostId,
      'ownerEmail': ownerEmail,
      'ownerUsername': ownerUsername,
      'createdAt': FieldValue.serverTimestamp(),
      'isPlaying': false,
      'currentTime': 0.0,
      'fileName': null,
      'fileDuration': 0,
    });
  }

  // Check if room exists
  Future<bool> checkRoomExists(String roomId) async {
    final doc = await _firestore.collection('rooms').doc(roomId).get();
    return doc.exists;
  }

  // Join Room with Email
  Future<void> joinRoom(
    String roomId,
    String userId, {
    String? username,
    String? email,
  }) async {
    final roomRef = _firestore.collection('rooms').doc(roomId);
    final roomSnapshot = await roomRef.get();

    if (!roomSnapshot.exists) {
      // Auto-create if not exists
      await createRoom(
        roomId,
        userId,
        ownerEmail: email,
        ownerUsername: username,
      );
    }

    // Check if host exists, if not claim it
    if (roomSnapshot.exists && roomSnapshot.data()?['hostId'] == null) {
      await roomRef.update({'hostId': userId});
    }

    // Add user to presence list
    await roomRef.collection('users').doc(userId).set({
      'userId': userId,
      'username': username ?? 'User',
      'email': email,
      'status': 'online',
      'lastSeen': FieldValue.serverTimestamp(),
    });
  }

  Future<void> leaveRoom(String roomId, String userId) async {
    await _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('users')
        .doc(userId)
        .delete();
  }

  Future<void> kickUser(String roomId, String userId) async {
    await leaveRoom(roomId, userId);
  }

  Future<void> assignNewHost(String roomId, String newHostId) async {
    await _firestore.collection('rooms').doc(roomId).update({
      'hostId': newHostId,
    });
  }

  Future<void> deleteRoom(String roomId) async {
    await _firestore.collection('rooms').doc(roomId).delete();
  }

  // Update Playback State
  Future<void> updatePlayback(
    String roomId,
    bool isPlaying,
    double currentTime,
  ) async {
    await _firestore.collection('rooms').doc(roomId).update({
      'isPlaying': isPlaying,
      'currentTime': currentTime,
      'lastUpdated': FieldValue.serverTimestamp(),
    });
  }

  // Update File Info
  Future<void> updateFileInfo(
    String roomId,
    String fileName,
    int duration,
  ) async {
    await _firestore.collection('rooms').doc(roomId).update({
      'fileName': fileName,
      'fileDuration': duration,
      'fileHash': null,
    });
  }

  // Send Chat Message
  Future<void> sendMessage(String roomId, String userId, String message) async {
    await _firestore.collection('rooms').doc(roomId).collection('chat').add({
      'userId': userId,
      'message': message,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  // Streams
  Stream<DocumentSnapshot> roomStream(String roomId) {
    return _firestore.collection('rooms').doc(roomId).snapshots();
  }

  Stream<List<Map<String, dynamic>>> roomUsersStream(String roomId) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('users')
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => doc.data()).toList());
  }

  Stream<QuerySnapshot> messagesStream(String roomId) {
    return _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('chat')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // Helper: Get Room Details
  Future<Map<String, dynamic>?> getRoomDetails(String roomId) async {
    final doc = await _firestore.collection('rooms').doc(roomId).get();
    if (doc.exists) return doc.data();
    return null;
  }

  Future<List<String>> getActiveRooms() async {
    final snapshot = await _firestore.collection('rooms').get();
    return snapshot.docs.map((doc) => doc.id).toList();
  }

  // Get rooms owned by specific email
  Future<List<Map<String, dynamic>>> getUserRooms(String ownerEmail) async {
    final snapshot =
        await _firestore
            .collection('rooms')
            .where('ownerEmail', isEqualTo: ownerEmail)
            .get();
    return snapshot.docs.map((doc) => doc.data()).toList();
  }
}
