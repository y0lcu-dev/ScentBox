import 'package:flutter/material.dart';

abstract final class AppColors {
  // Primary palette
  static const Color primary = Color(0xFF1A1A2E);
  static const Color secondary = Color(0xFFE94560);
  static const Color accent = Color(0xFFF5C518); // stars / rating

  // Light mode
  static const Color background = Color(0xFFFAFAFA);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF1A1A2E);
  static const Color textSecondary = Color(0xFF6B7280);
  static const Color border = Color(0xFFE5E7EB);

  // Dark mode
  static const Color darkBackground = Color(0xFF0F0F1A);
  static const Color darkSurface = Color(0xFF1A1A2E);
  static const Color darkTextPrimary = Color(0xFFF9FAFB);
  static const Color darkTextSecondary = Color(0xFF9CA3AF);

  // Status colors
  static const Color owned = Color(0xFF10B981);
  static const Color tried = Color(0xFF3B82F6);
  static const Color sampled = Color(0xFF8B5CF6);
  static const Color wishlist = Color(0xFFEC4899);
}
