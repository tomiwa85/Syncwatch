import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class FirestoreService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Create Room with Ownership
  Future<void> createRoom(
    String roomId,
    String hostId, {
    String? ownerEmail,
    String? ownerUsername,
    String? password, // Optional Password
  }) async {
    await _firestore.collection('rooms').doc(roomId).set({
      'roomId': roomId,
      'hostId': hostId,
      'ownerEmail': ownerEmail,
      'ownerUsername': ownerUsername,
      'password': password, // Store password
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

  Future<void> removeHost(String roomId) async {
    await _firestore.collection('rooms').doc(roomId).update({'hostId': null});
  }

  Future<void> deleteRoom(String roomId) async {
    final roomRef = _firestore.collection('rooms').doc(roomId);

    // 1. Delete 'users' subcollection
    final usersSnapshot = await roomRef.collection('users').get();
    for (var doc in usersSnapshot.docs) {
      await doc.reference.delete();
    }

    // 2. Delete 'chat' subcollection
    final chatSnapshot = await roomRef.collection('chat').get();
    for (var doc in chatSnapshot.docs) {
      await doc.reference.delete();
    }

    // 3. Delete 'chat_sessions' subcollection (if it exists, though it might be global)
    // The user mentioned "chat subcollections". Assuming messages are in 'chat'.
    // If there were other collections like 'chat_sessions' under room (unlikely based on current file), ignore.

    // 4. Delete the room document itself
    await roomRef.delete();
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

  // Create User Document
  Future<void> createUser(
    String userId,
    String? email,
    String? username,
  ) async {
    await _firestore.collection('users').doc(userId).set({
      'email': email,
      'username': username ?? 'User',
      'createdAt': FieldValue.serverTimestamp(),
      'lastActive': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  // Delete User Account and associated Firestore document
  Future<void> deleteAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // 1. Delete User Document from Firestore
    await _firestore.collection('users').doc(user.uid).delete();

    // 2. Delete Auth Account
    await user.delete();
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

  Future<List<Map<String, dynamic>>> getActiveRooms() async {
    final snapshot = await _firestore.collection('rooms').get();
    return snapshot.docs.map((doc) {
      final data = doc.data();
      final password = data['password'] as String?;
      return {
        'roomId': doc.id,
        'isLocked': password != null && password.isNotEmpty,
      };
    }).toList();
  }

  Stream<List<Map<String, dynamic>>> getActiveRoomsStream() {
    return _firestore
        .collection('rooms')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            final password = data['password'] as String?;
            return {
              'roomId': doc.id,
              'isLocked': password != null && password.isNotEmpty,
            };
          }).toList();
        });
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
