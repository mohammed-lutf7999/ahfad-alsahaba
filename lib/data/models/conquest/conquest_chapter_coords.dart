import 'package:flutter/material.dart';

import 'conquest_models.dart';

/// Measured normalized `(x, y)` coordinates along the 9:16 portrait caravan road
/// for all 10 Conquest Chapters (Stage 1 bottom → Stage 10 top).
class ConquestChapterCoords {
  ConquestChapterCoords._();

  static const List<Offset> ch1 = [
    Offset(0.35, 0.905),
    Offset(0.49, 0.825),
    Offset(0.58, 0.745),
    Offset(0.48, 0.665),
    Offset(0.43, 0.585),
    Offset(0.57, 0.505),
    Offset(0.53, 0.430),
    Offset(0.39, 0.355),
    Offset(0.57, 0.280),
    Offset(0.49, 0.195),
  ];

  static const List<Offset> ch2 = [
    Offset(0.33, 0.905),
    Offset(0.44, 0.825),
    Offset(0.56, 0.745),
    Offset(0.50, 0.665),
    Offset(0.44, 0.585),
    Offset(0.57, 0.505),
    Offset(0.50, 0.430),
    Offset(0.41, 0.355),
    Offset(0.59, 0.280),
    Offset(0.50, 0.195),
  ];

  static const List<Offset> ch3 = [
    Offset(0.33, 0.905),
    Offset(0.43, 0.825),
    Offset(0.55, 0.745),
    Offset(0.49, 0.665),
    Offset(0.44, 0.585),
    Offset(0.58, 0.505),
    Offset(0.45, 0.430),
    Offset(0.48, 0.355),
    Offset(0.60, 0.280),
    Offset(0.49, 0.195),
  ];

  static const List<Offset> ch4 = [
    Offset(0.47, 0.905),
    Offset(0.49, 0.825),
    Offset(0.59, 0.745),
    Offset(0.46, 0.665),
    Offset(0.43, 0.585),
    Offset(0.58, 0.505),
    Offset(0.48, 0.430),
    Offset(0.42, 0.355),
    Offset(0.60, 0.280),
    Offset(0.50, 0.195),
  ];

  // Ch5 Iraq & Persia (mirrored Ch1 sandy caravan road)
  static const List<Offset> ch5 = [
    Offset(0.65, 0.905),
    Offset(0.51, 0.825),
    Offset(0.42, 0.745),
    Offset(0.52, 0.665),
    Offset(0.57, 0.585),
    Offset(0.43, 0.505),
    Offset(0.47, 0.430),
    Offset(0.61, 0.355),
    Offset(0.43, 0.280),
    Offset(0.51, 0.195),
  ];

  // Ch6 Transoxiana & Silk Road (measured bespoke Bukhara/Samarkand road)
  static const List<Offset> ch6 = [
    Offset(0.30, 0.905),
    Offset(0.45, 0.825),
    Offset(0.57, 0.745),
    Offset(0.36, 0.665),
    Offset(0.50, 0.585),
    Offset(0.62, 0.505),
    Offset(0.46, 0.430),
    Offset(0.38, 0.355),
    Offset(0.55, 0.280),
    Offset(0.46, 0.195),
  ];

  // Ch7 Sindh & Indus (mirrored Ch3 coastal & river road)
  static const List<Offset> ch7 = [
    Offset(0.67, 0.905),
    Offset(0.57, 0.825),
    Offset(0.45, 0.745),
    Offset(0.51, 0.665),
    Offset(0.56, 0.585),
    Offset(0.42, 0.505),
    Offset(0.55, 0.430),
    Offset(0.52, 0.355),
    Offset(0.40, 0.280),
    Offset(0.51, 0.195),
  ];

  // Ch8 Baghdad & Golden Age (mirrored palace & Tigris garden road)
  static const List<Offset> ch8 = [
    Offset(0.53, 0.905),
    Offset(0.51, 0.825),
    Offset(0.41, 0.745),
    Offset(0.54, 0.665),
    Offset(0.57, 0.585),
    Offset(0.42, 0.505),
    Offset(0.52, 0.430),
    Offset(0.58, 0.355),
    Offset(0.40, 0.280),
    Offset(0.50, 0.195),
  ];

  // Ch9 Hattin, Jerusalem & Ain Jalut (measured bespoke Levant-Jerusalem road)
  static const List<Offset> ch9 = [
    Offset(0.33, 0.905),
    Offset(0.46, 0.825),
    Offset(0.57, 0.745),
    Offset(0.48, 0.665),
    Offset(0.41, 0.585),
    Offset(0.58, 0.505),
    Offset(0.52, 0.430),
    Offset(0.39, 0.355),
    Offset(0.53, 0.280),
    Offset(0.58, 0.195),
  ];

  // Ch10 Constantinople & Bosphorus (measured bespoke Bosphorus walls road)
  static const List<Offset> ch10 = [
    Offset(0.42, 0.905),
    Offset(0.64, 0.825),
    Offset(0.68, 0.745),
    Offset(0.45, 0.665),
    Offset(0.28, 0.585),
    Offset(0.34, 0.505),
    Offset(0.48, 0.430),
    Offset(0.65, 0.355),
    Offset(0.68, 0.280),
    Offset(0.46, 0.195),
  ];

  static List<Offset> forChapter(int chapterId) {
    return switch (chapterId) {
      2 => ch2,
      3 => ch3,
      4 => ch4,
      5 => ch5,
      6 => ch6,
      7 => ch7,
      8 => ch8,
      9 => ch9,
      10 => ch10,
      _ => ch1,
    };
  }
}

/// Shared factory ensuring chest positions (`4/7/10`) and Boss flags (`5/10`)
/// match live `025b` Supabase RPC constraints across all 10 chapters.
ConquestStage buildConquestStage({
  required int ch,
  required int num,
  required String title,
  required String hijriDate,
  required String microLore,
  required String fullStory,
  bool isLandmark = false,
  String? bossTitleId,
  String? bossTitleName,
  String? bossScrollId,
  String? bossScrollTitle,
}) {
  final coords = ConquestChapterCoords.forChapter(ch);
  final pos = coords[(num - 1).clamp(0, coords.length - 1)];
  final chestCoins = num == 4
      ? 250
      : num == 7
          ? 350
          : num == 10
              ? 500
              : 0;
  return ConquestStage(
    chapterId: ch,
    stageNumber: num,
    title: title,
    hijriDate: hijriDate,
    microLore: microLore,
    fullStory: fullStory,
    x: pos.dx,
    y: pos.dy,
    isBoss: num == 5 || num == 10,
    isLandmark: isLandmark,
    chestCoins: chestCoins,
    bossTitleId: bossTitleId,
    bossTitleName: bossTitleName,
    bossScrollId: bossScrollId,
    bossScrollTitle: bossScrollTitle,
  );
}
