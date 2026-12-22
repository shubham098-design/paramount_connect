import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  static TextStyle get title => GoogleFonts.inter(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );
  static TextStyle get subtitle =>
      GoogleFonts.inter(fontSize: 13, color: AppColors.muted, height: 1.4);
  static TextStyle get body =>
      GoogleFonts.inter(fontSize: 14, color: AppColors.text, height: 1.4);
  static TextStyle get section => GoogleFonts.inter(
    fontSize: 16,
    fontWeight: FontWeight.w700,
    color: AppColors.text,
  );
}
