import 'dart:math' as math;

enum DoctorTuiDensity { constrained, compact, standard, wide }

final class DoctorTuiLayout {
  const DoctorTuiLayout({
    required this.viewportWidth,
    required this.viewportHeight,
    required this.contentWidth,
    required this.density,
  });

  factory DoctorTuiLayout.fromViewport(int width, int height) {
    final safeWidth = width.clamp(20, 500);
    final safeHeight = height.clamp(8, 200);
    final density = safeWidth < 40 || safeHeight < 12
        ? DoctorTuiDensity.constrained
        : safeWidth < 60
        ? DoctorTuiDensity.compact
        : safeWidth < 100
        ? DoctorTuiDensity.standard
        : DoctorTuiDensity.wide;
    return DoctorTuiLayout(
      viewportWidth: safeWidth,
      viewportHeight: safeHeight,
      contentWidth: math.min(safeWidth, 96),
      density: density,
    );
  }

  final int viewportWidth;
  final int viewportHeight;
  final int contentWidth;
  final DoctorTuiDensity density;
}
