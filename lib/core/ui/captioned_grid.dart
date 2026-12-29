import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Grid of art (width × [aspect]) with a fixed [caption] strip underneath.
///
/// Columns are worked out from [maxWidth], and the caption keeps its height
/// when the cell shrinks, so a long title cannot push the picture out. Ported
/// from VyseTV's `captionedGrid` unchanged: the layout is the feature.
Widget captionedGrid({
  required double maxWidth,
  required double aspect,
  required double caption,
  required int itemCount,
  required IndexedWidgetBuilder itemBuilder,
  double spacing = 12,
  double runSpacing = 16,
}) => SliverGrid.builder(
  gridDelegate: _CaptionedGridDelegate(
    maxWidth: maxWidth,
    aspect: aspect,
    caption: caption,
    spacing: spacing,
    runSpacing: runSpacing,
  ),
  itemCount: itemCount,
  itemBuilder: itemBuilder,
);

/// The layout of [captionedGrid], worked out from the width as the grid lays
/// itself out rather than from a `LayoutBuilder` (which would rebuild every
/// cell on screen once per frame of a scroll).
class _CaptionedGridDelegate extends SliverGridDelegate {
  const _CaptionedGridDelegate({
    required this.maxWidth,
    required this.aspect,
    required this.caption,
    required this.spacing,
    required this.runSpacing,
  });

  final double maxWidth;
  final double aspect;
  final double caption;
  final double spacing;
  final double runSpacing;

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final cross = constraints.crossAxisExtent;
    final cols = math.max(1, ((cross + spacing) / (maxWidth + spacing)).ceil());
    final w = math.max(0.0, cross - spacing * (cols - 1)) / cols;
    final h = w * aspect + caption;
    return SliverGridRegularTileLayout(
      crossAxisCount: cols,
      mainAxisStride: h + runSpacing,
      crossAxisStride: w + spacing,
      childMainAxisExtent: h,
      childCrossAxisExtent: w,
      reverseCrossAxis: axisDirectionIsReversed(constraints.crossAxisDirection),
    );
  }

  @override
  bool shouldRelayout(_CaptionedGridDelegate old) =>
      old.maxWidth != maxWidth ||
      old.aspect != aspect ||
      old.caption != caption ||
      old.spacing != spacing ||
      old.runSpacing != runSpacing;
}
