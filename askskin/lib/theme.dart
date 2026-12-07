import 'package:flutter/material.dart';

/// AskSkin 디자인 토큰 — 딥 포레스트 그린 + 크림 베이지 톤.
class AppColors {
  static const forest = Color(0xFF1E3A2C); // 메인 다크 그린 (전송 버튼, 강조)
  static const forestDeep = Color(0xFF122419); // 카메라/스플래시 배경
  static const moss = Color(0xFF4B6B50); // 보조 그린
  static const leaf = Color(0xFF3F7D4E); // 체크 아이콘
  static const cream = Color(0xFFF4EFE6); // 배경 상단
  static const sand = Color(0xFFE7DFD0); // 배경 하단
  static const card = Color(0xFFFAF7F1); // 봇 말풍선 / 카드
  static const userBubble = Color(0xFFE4DCCD); // 사용자 말풍선
  static const chip = Color(0xFFF1EBDF);
  static const line = Color(0xFFD9CFBE);
  static const ink = Color(0xFF2A2A25); // 본문 텍스트
  static const inkSoft = Color(0xFF6E6A60);
  static const warn = Color(0xFFC0533F); // 트러블 마커
  static const amber = Color(0xFFD9A441);
}

const kBgGradient = LinearGradient(
  begin: Alignment.topCenter,
  end: Alignment.bottomCenter,
  colors: [AppColors.cream, AppColors.sand],
);

ThemeData buildTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.forest,
      primary: AppColors.forest,
      surface: AppColors.cream,
    ),
    scaffoldBackgroundColor: AppColors.cream,
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: AppColors.ink,
      displayColor: AppColors.ink,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      foregroundColor: AppColors.ink,
      centerTitle: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.forest,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.forest,
        minimumSize: const Size.fromHeight(54),
        side: const BorderSide(color: AppColors.line),
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.forest,
    ),
  );
}

const kDisclaimer = '본 결과는 의학적 진단이 아닙니다. 정확한 치료는 피부과 전문의와 상담하세요.';
