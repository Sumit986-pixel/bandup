import 'package:flutter/material.dart';

/// Palette taken from docs/mockups/bandup_mvp_screens.html.
abstract final class AppColors {
  // Brand (indigo)
  static const primary = Color(0xFF4338CA);
  static const primaryDark = Color(0xFF3730A3);
  static const primarySoft = Color(0xFFEEF2FF); // icon tiles
  static const primaryBorder = Color(0xFFC7D2FE); // inactive dots, bars
  static const primaryPale = Color(0xFFE0E7FF); // text on indigo
  static const primaryMuted = Color(0xFFA5B4FC);
  static const primaryInk = Color(0xFF312E81); // text on primarySoft
  static const onPrimary = Colors.white;

  // Estimates / fillers (amber)
  static const amber = Color(0xFFF59E0B);
  static const amberSoft = Color(0xFFFEF3C7);
  static const amberDark = Color(0xFFB45309);
  static const amberPale = Color(0xFFFFFBEB); // tip card
  static const amberInk = Color(0xFF78350F); // text on amberPale
  static const amberText = Color(0xFF92400E); // "Estimate" note on Results

  // Backgrounds
  static const background = Color(0xFFF6F7FB); // app screens
  static const testBackground = Color(0xFF14123A); // in-test screens
  static const testSurface = Color(0xFF2E2A6B); // avatar ring, idle bars
  static const testSurfaceHigh = Color(0xFF3B3690); // avatar disc, borders
  static const testInput = Color(0xFF1E1B4B); // notes, waveform box
  static const testProgressDone = Color(0xFF818CF8);
  static const speakRing = Color(0xFFF87171); // Part 2 "Speak now" timer
  static const surface = Colors.white;

  // Text
  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF4B5563);
  static const textBody = Color(0xFF374151); // transcript on Feedback
  static const textOnDark = Colors.white;
  static const textOnDarkMuted = Color(0xFFA5B4FC);

  // Status
  static const success = Color(0xFF047857);
  static const successSoft = Color(0xFFECFDF5);
  static const successTrack = Color(0xFFA7F3D0);
  static const successInk = Color(0xFF065F46); // text on successSoft
  static const amberBright = Color(0xFFFBBF24); // band chip on Welcome
  static const error = Color(0xFFDC2626);
  static const errorDark = Color(0xFFB91C1C);
  static const errorSoft = Color(0xFFFEF2F2);
  static const errorTrack = Color(0xFFFECACA);

  // Lines
  static const track = Color(0xFFE5E7EB);
  static const border = Color(0xFFD1D5DB);
  static const divider = Color(0xFFF3F4F6);
}
