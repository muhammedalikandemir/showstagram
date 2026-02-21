class Responsive {
  static const double mediumBreakpoint = 700;
  static const double expandedBreakpoint = 1100;

  static bool isMedium(double width) => width >= mediumBreakpoint;
  static bool isExpanded(double width) => width >= expandedBreakpoint;

  static int adaptiveGridCount(
    double width, {
    int compact = 3,
    int medium = 4,
    int expanded = 5,
  }) {
    if (isExpanded(width)) return expanded;
    if (isMedium(width)) return medium;
    return compact;
  }

  static double contentMaxWidth(double width) {
    if (isExpanded(width)) return 900;
    if (isMedium(width)) return 720;
    return width;
  }
}
