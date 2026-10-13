import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

const uygulamaAdi = 'Lonca';

/// Koyu, oyuncu dostu renkler.
class Renk {
  static const zemin = Color(0xFF15161C); // sunucu rayı
  static const panel = Color(0xFF1C1D25); // kanal ve üye panelleri
  static const sohbet = Color(0xFF23242E); // sohbet alanı
  static const yuzey = Color(0xFF2C2E3A); // giriş kutuları, kartlar
  static const vurgu = Color(0xFF7C5CFF);
  static const vurguAcik = Color(0xFFA48CFF);
  static const yazi = Color(0xFFE8E8F0);
  static const soluk = Color(0xFF9A9CB0);
  static const cizgi = Color(0xFF2F3140);
  static const tehlike = Color(0xFFFF5C6C);
  static const cevrim = Color(0xFF3DDC97);
}

/// Kullanıcıya uid'den türeyen sabit bir avatar rengi verir.
Color avatarRengi(String uid) {
  const renkler = [
    Color(0xFF7C5CFF),
    Color(0xFF3DDC97),
    Color(0xFFFF8A5C),
    Color(0xFF4FB3FF),
    Color(0xFFFF5CA8),
    Color(0xFFFFC83D),
    Color(0xFF5CE1E6),
  ];
  var toplam = 0;
  for (final c in uid.codeUnits) {
    toplam = (toplam * 31 + c) & 0x7fffffff;
  }
  return renkler[toplam % renkler.length];
}

ThemeData temaOlustur() {
  final temel = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Renk.vurgu,
      brightness: Brightness.dark,
      primary: Renk.vurgu,
      surface: Renk.sohbet,
      error: Renk.tehlike,
    ),
    scaffoldBackgroundColor: Renk.sohbet,
  );
  return temel.copyWith(
    textTheme: GoogleFonts.interTextTheme(temel.textTheme).apply(
      bodyColor: Renk.yazi,
      displayColor: Renk.yazi,
    ),
    dividerTheme: const DividerThemeData(color: Renk.cizgi, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Renk.yuzey,
      hintStyle: const TextStyle(color: Renk.soluk),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Renk.vurgu,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 46),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Renk.panel,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    tooltipTheme: const TooltipThemeData(
      decoration: BoxDecoration(
        color: Color(0xFF0E0F13),
        borderRadius: BorderRadius.all(Radius.circular(6)),
      ),
      textStyle: TextStyle(color: Renk.yazi, fontSize: 13),
    ),
  );
}
