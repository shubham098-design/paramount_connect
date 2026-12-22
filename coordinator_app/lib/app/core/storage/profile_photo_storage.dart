import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../network/api_helper.dart';

class ProfilePhotoStorage {
  static const _pathKeyPrefix = 'coordinator_profile_photo_path_';

  static String _keyFor(String coordinatorId) =>
      '$_pathKeyPrefix${coordinatorId.trim()}';

  static Future<String?> readPath(String coordinatorId) async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_keyFor(coordinatorId));
  }

  static Future<void> savePath(String coordinatorId, String path) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(_keyFor(coordinatorId), path);
    if (!saved) throw Exception('Could not save the profile photo path.');
  }

  static Future<File> fetchFromServer(String coordinatorId) async {
    final bytes = await ApiHelper.getBytes('coordinator/profile/photo');
    final directory = await getApplicationDocumentsDirectory();
    final safeId = coordinatorId.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    final file = File(
      '${directory.path}${Platform.pathSeparator}'
      'coordinator_profile_photo_$safeId.jpg',
    );
    await file.writeAsBytes(bytes, flush: true);
    await savePath(coordinatorId, file.path);
    return file;
  }

  static Future<void> clearPath(String coordinatorId) async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(_keyFor(coordinatorId));
    if (!removed) throw Exception('Could not remove the profile photo path.');
  }
}
