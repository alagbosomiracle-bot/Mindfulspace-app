
import 'package:flutter/material.dart';

/// Consistent spacing values for MindfulSpace.
abstract final class Space {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 24;
  static const double xl = 32;
  static const double xxl = 48;
}

/// Consistent corner radii for surfaces and controls.
abstract final class Corner {
  static const double small = 14;
  static const double medium = 20;
  static const double large = 28;

  static const double card = large;
  static const double field = medium;

  static BorderRadius get smallRadius =>
      BorderRadius.circular(small);

  static BorderRadius get mediumRadius =>
      BorderRadius.circular(medium);

  static BorderRadius get largeRadius =>
      BorderRadius.circular(large);

  static BorderRadius get cardRadius =>
      BorderRadius.circular(card);
}
