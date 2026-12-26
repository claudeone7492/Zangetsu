import 'package:flutter/material.dart';

import '../../core/di/injector.dart';
import '../../core/app_mode.dart';
import '../../core/tv/tv_focusable.dart';

/// Wraps a tappable row so a D-pad can reach it.
///
/// The music screens are the only ones in the app built from plain
/// [ListTile]s and bare gestures, and on a TV neither is focusable on its own:
/// the viewer sees a list they cannot move through. On a phone [isTv] is false
/// and this is a plain [GestureDetector], so the phone layout is unchanged.
class MusicTap extends StatelessWidget {
  const MusicTap({
    super.key,
    required this.onTap,
    required this.child,
    this.label,
    this.radius = 10,
  });

  final VoidCallback onTap;
  final Widget child;
  final String? label;
  final double radius;

  static bool get isTv => sl.isRegistered<AppMode>() && sl<AppMode>().isTv;

  @override
  Widget build(BuildContext context) {
    if (!isTv) return GestureDetector(onTap: onTap, child: child);
    return TvFocusable(
      onTap: onTap,
      semanticLabel: label,
      borderRadius: radius,
      child: child,
    );
  }
}
