import 'dart:ui';

/// Main colours the user can choose for the app. The first is the default.
enum ThemeColor {
  terracotta(Color(0xFF91472F)),
  forest(Color(0xFF3D6B4F)),
  ocean(Color(0xFF2E5E8C)),
  plum(Color(0xFF74487A)),
  slate(Color(0xFF4F5D6B));

  const ThemeColor(this.seed);

  /// The colour the app's light and dark palettes are generated from.
  final Color seed;

  /// The colour saved as [name], or the default for anything else: a missing
  /// value, or one written by a newer version of the app.
  static ThemeColor fromName(Object? name) =>
      values.asNameMap()[name] ?? terracotta;
}
