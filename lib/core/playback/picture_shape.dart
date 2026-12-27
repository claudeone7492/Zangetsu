import 'dart:ui' show Size;

/// The picture's shape on the screen.
///
/// Fit shows the whole picture at its own shape, with black bars where the
/// screen is another shape; Fill crops it to cover the screen; Stretch pulls it
/// to the screen's shape. The three fixed shapes force a picture to be shown as
/// 16:9, 4:3 or 21:9, for a file that says the wrong shape (an old show
/// squeezed into a wide frame).
///
/// mpv crops with `panscan` and changes the shape with
/// `video-aspect-override`; Fit, Fill and Stretch are remembered because they
/// are about the device's screen, a forced shape lasts until the player closes.
enum PictureShape {
  fit('fit', 'Fit'),
  fill('fill', 'Fill'),
  stretch('stretch', 'Stretch'),
  wide('16:9', '16:9'),
  square('4:3', '4:3'),
  cinema('21:9', '21:9');

  const PictureShape(this.id, this.label);

  /// What is kept in settings, and for the forced shapes what mpv is given.
  final String id;
  final String label;

  bool get kept => index <= PictureShape.stretch.index;

  /// The remembered shape, from what settings holds; Fit for anything else.
  static PictureShape fromId(String? id) => values.firstWhere(
    (s) => s.kept && s.id == id,
    orElse: () => fit,
  );

  /// What a button moves on to: Fit, Fill, Stretch and round again (a forced
  /// shape goes back to Fit).
  PictureShape get next => switch (this) {
    fit => fill,
    fill => stretch,
    _ => fit,
  };

  /// mpv's `panscan`: 1 crops the picture until it covers the screen.
  String get panscan => this == fill ? '1.0' : '0';

  /// mpv's `video-aspect-override` for a picture drawn in [box]: the forced
  /// shape; for Stretch the box's own shape (which pulls the picture to it);
  /// `no` for the picture's own shape.
  String aspectOverride(Size? box) {
    switch (this) {
      case wide || square || cinema:
        return id;
      case stretch:
        if (box == null || box.height <= 0) return 'no';
        return (box.width / box.height).toStringAsFixed(4);
      case fit || fill:
        return 'no';
    }
  }
}
