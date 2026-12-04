import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast.dart';
import 'package:sembast/sembast_io.dart';

/// Android, iOS and desktop: one sembast file in the app's support directory
/// (private to the app, not backed up to shared storage).
Future<Database> openPlatformDatabase(String name) async {
  final dir = await getApplicationSupportDirectory();
  return databaseFactoryIo.openDatabase('${dir.path}/$name');
}
