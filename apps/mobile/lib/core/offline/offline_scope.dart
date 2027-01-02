/// The tenant scope of on-device data: `<accountId>:<userId>` of the signed-in
/// session, or null when signed out. Cached responses and queued writes are
/// stored under it and only ever read back under the same scope.
class OfflineScope {
  OfflineScope._();

  static String? current;

  static String of(String accountId, String userId) => '$accountId:$userId';
}
