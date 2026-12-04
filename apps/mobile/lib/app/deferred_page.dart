import 'package:flutter/material.dart';

/// A route whose screen lives in a deferred library: on the web the screen's
/// code is a separate download, fetched the first time the route opens, which
/// keeps it out of the first load. Elsewhere `loadLibrary` resolves at once.
class DeferredPage extends StatelessWidget {
  const DeferredPage({super.key, required this.load, required this.builder});

  final Future<void> Function() load;
  final Widget Function() builder;

  static final _loaded = <Future<void> Function(), Future<void>>{};

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loaded.putIfAbsent(load, load),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done && !snapshot.hasError) return builder();
        if (snapshot.hasError) {
          // Offline before the chunk was ever cached: allow a retry later.
          _loaded.remove(load);
          return const Scaffold(body: Center(child: Icon(Icons.cloud_off_rounded)));
        }
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
    );
  }
}
