import 'package:sembast/sembast.dart';
import 'package:sembast_web/sembast_web.dart';

/// Web: sembast on IndexedDB (per origin, survives reloads and offline starts).
Future<Database> openPlatformDatabase(String name) => databaseFactoryWeb.openDatabase(name);
