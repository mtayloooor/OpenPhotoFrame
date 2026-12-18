import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../domain/interfaces/playlist_strategy.dart';

/// Keeps the photo order's place in `playlist_state.json` in the app's data
/// folder (fork), so a restart or an update carries on where it left off.
class FilePlaylistStateStore implements PlaylistStateStore {
  final Future<Directory> Function() _docs;

  FilePlaylistStateStore({Future<Directory> Function()? documentsDirectory})
      : _docs = documentsDirectory ?? getApplicationDocumentsDirectory;

  Future<File> _file() async => File('${(await _docs()).path}/playlist_state.json');

  @override
  Future<Map<String, dynamic>?> load() async {
    final file = await _file();
    if (!await file.exists()) return null;
    final data = jsonDecode(await file.readAsString());
    return data is Map<String, dynamic> ? data : null;
  }

  @override
  Future<void> save(Map<String, dynamic> state) async {
    final file = await _file();
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(state), flush: true);
    await tmp.rename(file.path);
  }
}
