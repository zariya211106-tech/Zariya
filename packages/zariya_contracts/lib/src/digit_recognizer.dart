import 'dart:ui' as ui;

/// Handwritten digit recognition. Implemented by the ML team (e.g. the MNIST/TFLite classifier).
///
/// The Base App owns the drawing surface. When the user finishes drawing one digit (they lift
/// their finger and pause), the app crops that digit and calls [recognize].
abstract class DigitRecognizer {
  /// [digitImage] is black ink on a white background, cropped around the drawn digit with some
  /// padding, at screen resolution. Read pixels with `digitImage.toByteData()`, then resize and
  /// normalise as your model needs. It is disposed once the returned future completes.
  ///
  /// Returns the digit 0-9, or null if it could not be recognised confidently (the app then
  /// asks the user to "draw a clearer digit"). Keep it fast: the user is waiting to hear it.
  Future<int?> recognize(ui.Image digitImage);

  /// Release model resources.
  void close() {}
}
