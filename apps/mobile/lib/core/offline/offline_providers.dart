import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'response_cache.dart';

/// Stale-while-revalidate for a provider that reads [path]: when the network
/// answer for it arrives after the cached copy was already shown, the
/// provider re-reads (and gets the fresh answer without another request).
void refreshWhenRevalidated(Ref ref, String path) {
  final sub = ResponseCache.instance.updates
      .where((key) => key == path || key.startsWith('$path?') || key.startsWith('$path#'))
      .listen((_) => ref.invalidateSelf());
  ref.onDispose(sub.cancel);
}
