import 'dart:io';
import 'dart:async';
import 'package:media_kit/media_kit.dart';

class FileUtils {
  /// Returns the file name and duration in seconds.
  /// Result: { 'name': String, 'duration': int (seconds) }
  static Future<Map<String, dynamic>> getVideoDetails(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) throw Exception("File not found");

    // Strictly get the last segment as filename, handling both / and \
    final name = filePath.split(Platform.pathSeparator).last;

    // Create a temporary player to get duration
    final player = Player();
    // We need to initialize media_kit if not already?
    // Usually main() does it. We assume main() calls MediaKit.ensureInitialized()

    await player.open(Media(filePath), play: false);

    // Wait a bit for metadata? or listen to stream
    // media_kit 1.x logic:
    Duration? duration;
    // We can define a timeout
    final completer = Completer<Duration>();

    final sub = player.stream.duration.listen((d) {
      if (d != Duration.zero && !completer.isCompleted) {
        completer.complete(d);
      }
    });

    try {
      duration = await completer.future.timeout(const Duration(seconds: 3));
    } catch (e) {
      print("Error getting duration: $e");
      duration = Duration.zero;
    } finally {
      await sub.cancel();
      await player.dispose();
    }

    return {'name': name, 'duration': duration.inSeconds};
  }
}
