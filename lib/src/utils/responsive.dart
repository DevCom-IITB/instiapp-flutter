import 'package:flutter/material.dart';

// Two ways to scale a design value to the current screen:
//   Responsive(context).w(16) / .h(16) / .sp(16)  -> 411 x 914 design
//   Responsive.width(16, context) / .height / .text -> 412 x 917 design
class Responsive {
  final BuildContext context;
  final double baseWidth;
  final double baseHeight;
  final double bottomPadding;

  Responsive(this.context,
      {this.baseWidth = 411, this.baseHeight = 914, this.bottomPadding = 0});

  double w(double px) => MediaQuery.of(context).size.width * (px / baseWidth);
  double h(double px) =>
      (MediaQuery.of(context).size.height - bottomPadding) * (px / baseHeight);
  double sp(double px) => w(px); // scale text with width

  static const double _designWidth = 412.0;
  static const double _designHeight = 917.0;

  static double width(double size, BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    return size * (screenWidth / _designWidth);
  }

  static double height(double size, BuildContext context) {
    double screenHeight = MediaQuery.of(context).size.height;
    return size * (screenHeight / _designHeight);
  }

  static double text(double size, BuildContext context) {
    double screenWidth = MediaQuery.of(context).size.width;
    return size * (screenWidth / _designWidth);
  }
}

// ================================================
// Enhanced scaling helpers for 412 x 912 reference
// ================================================
// Keep existing percentage API intact, and add pixel-scale based on a design
// size so you can write: RS.sw(context, 16), RS.sh(context, 24),
// RS.s(context, 12) for uniform scaling (icon sizes, radii, font sizes).

class RS {
  static const double baseW = 412.0; // reference width
  static const double baseH = 912.0; // reference height

  static Size _size(BuildContext context) => MediaQuery.of(context).size;

  /// Scale width-based pixel (designed for 412)
  static double sw(BuildContext context, double px) {
    final s = _size(context);
    return s.width / baseW * px;
  }

  /// Scale height-based pixel (designed for 912)
  static double sh(BuildContext context, double px) {
    final s = _size(context);
    return s.height / baseH * px;
  }

  /// Uniform scale: good for fontSize, icon, radius, gaps.
  /// Uses the smaller of width/height scale to maintain aspect feel.
  static double s(BuildContext context, double px) {
    final s = _size(context);
    final scaleW = s.width / baseW;
    final scaleH = s.height / baseH;
    final scale = scaleW < scaleH ? scaleW : scaleH;
    return px * scale;
  }

  /// Text scaling that also respects the user's accessibility textScaleFactor
  static double sp(BuildContext context, double px) {
    final scaled = s(context, px);
    final tsf = MediaQuery.of(context).textScaleFactor;
    return scaled * tsf.clamp(1.0, 1.3); // optional clamp to avoid huge blow-ups
  }
}

