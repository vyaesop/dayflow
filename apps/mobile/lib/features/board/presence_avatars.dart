import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
import '../../ui/widgets/df_avatar.dart';

/// Overlapping avatars of the other people viewing a board right now, fed by
/// realtime presence. Renders nothing when you are alone.
class PresenceAvatars extends StatelessWidget {
  const PresenceAvatars({super.key, required this.viewers, this.meUserId, this.max = 3});

  final List<BoardViewer> viewers;

  /// Left out of the row — you know you are here.
  final String? meUserId;
  final int max;

  static const _size = 24.0;
  static const _overlap = 8.0;

  @override
  Widget build(BuildContext context) {
    final others = viewers.where((v) => v.userId != meUserId).toList();
    if (others.isEmpty) return const SizedBox.shrink();
    final shown = others.take(max).toList();
    final extra = others.length - shown.length;
    final ring = Theme.of(context).scaffoldBackgroundColor;
    final count = shown.length + (extra > 0 ? 1 : 0);

    return Tooltip(
      message: context.l10n.presenceViewingNow(
        others.map((v) => v.fullName.isEmpty ? context.l10n.commonSomeone : v.fullName).join(', '),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: DfSpacing.xxs),
        child: SizedBox(
          width: _size + (count - 1) * (_size - _overlap) + 4,
          height: _size + 4,
          child: Stack(children: [
            for (final (index, viewer) in shown.indexed)
              Positioned(
                left: index * (_size - _overlap),
                child: _Ringed(
                  ring: ring,
                  child: DfAvatar(
                    name: viewer.fullName.isEmpty ? '?' : viewer.fullName,
                    seed: viewer.userId,
                    imageUrl: viewer.avatarUrl,
                    size: _size,
                  ),
                ),
              ),
            if (extra > 0)
              Positioned(
                left: shown.length * (_size - _overlap),
                child: _Ringed(
                  ring: ring,
                  child: Container(
                    width: _size,
                    height: _size,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: DfColors.textTertiary,
                      borderRadius: BorderRadius.circular(_size * 0.32),
                    ),
                    child: Text(
                      '+$extra',
                      style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Ringed extends StatelessWidget {
  const _Ringed({required this.ring, required this.child});

  final Color ring;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: ring, borderRadius: BorderRadius.circular(PresenceAvatars._size * 0.4)),
        child: child,
      );
}
