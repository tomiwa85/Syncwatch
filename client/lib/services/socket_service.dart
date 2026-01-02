import 'package:socket_io_client/socket_io_client.dart' as IO;
import 'package:shared_preferences/shared_preferences.dart';

class SocketService {
  IO.Socket? _socket;
  String _serverUrl = 'http://localhost:3000'; // Default, will be overwritten

  IO.Socket get socket => _socket!;

  bool get isConnected => _socket?.connected ?? false;

  Future<void> initSocket() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = prefs.getString('server_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      _serverUrl = savedUrl;
    }

    final socket = IO.io(
      _serverUrl,
      IO.OptionBuilder()
          .setTransports(['websocket'])
          .disableAutoConnect()
          .build(),
    );
    _socket = socket;

    socket.connect();

    socket.onConnect((_) {
      print('Connected to socket server');
    });

    socket.onDisconnect((_) => print('Disconnected from socket server'));
    socket.onConnectError((err) => print('Connect Error: $err'));
    socket.onError((err) => print('Error: $err'));
  }

  void joinRoom(
    String roomId,
    String fileHash,
    Function(Map<String, dynamic>) callback,
  ) {
    _socket?.emitWithAck(
      'join_room',
      {'roomId': roomId, 'fileHash': fileHash},
      ack: (data) {
        callback(Map<String, dynamic>.from(data));
      },
    );
  }

  void sendPlaybackAction(String roomId, String type, double currentTime) {
    _socket?.emit('playback_action', {
      'roomId': roomId,
      'type': type,
      'currentTime': currentTime,
    });
  }

  void updateFileHash(String roomId, String fileHash) {
    _socket?.emit('update_file_hash', {'roomId': roomId, 'fileHash': fileHash});
  }

  void sendSyncTime(String roomId, double currentTime) {
    _socket?.emit('sync_time', {'roomId': roomId, 'currentTime': currentTime});
  }

  void sendMessage(String roomId, String message) {
    _socket?.emit('chat_message', {
      'roomId': roomId,
      'message': message,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  void getRooms(Function(List<dynamic>) callback) {
    _socket?.emitWithAck(
      'get_rooms',
      {},
      ack: (data) {
        if (data is List) {
          callback(data);
        }
      },
    );
  }

  void dispose() {
    _socket?.disconnect();
    _socket?.dispose();
  }
}
