
import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  // PALET WARNA SIMPONI UKMPK
  static const Color deepNavy = Color(0xFF173B50);
  static const Color teal = Color(0xFF176A78);
  static const Color lightGray = Color(0xFFEAF0F8);
  static const Color white = Color(0xFFFFFFFF);
  static const Color softTerracotta = Color(0xFFD96B45);

  // Alias kompatibilitas
  static const Color warmYellow = teal;
  static const Color warmIvory = lightGray;

  static ThemeData get theme => ThemeData(
        useMaterial3: true,

        colorScheme: ColorScheme.fromSeed(
          seedColor: deepNavy,
          primary: deepNavy,
          secondary: teal,
          surface: white,
          onSurface: deepNavy,
          error: softTerracotta,
        ),

        scaffoldBackgroundColor: lightGray,

        // APP BAR
        appBarTheme: const AppBarTheme(
          backgroundColor: deepNavy,
          foregroundColor: white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            color: white,
            fontSize: 18,
            fontWeight: FontWeight.w600,
          ),
          iconTheme: IconThemeData(color: white),
        ),

        // BUTTON
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: deepNavy,
            foregroundColor: white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            padding: const EdgeInsets.symmetric(vertical: 14),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),

        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: teal,
          ),
        ),

        // INPUT
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: lightGray),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: lightGray),
          ),
          focusedBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide(color: teal, width: 2),
          ),
          errorBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide(color: softTerracotta),
          ),
          focusedErrorBorder: const OutlineInputBorder(
            borderRadius: BorderRadius.all(Radius.circular(8)),
            borderSide: BorderSide(
              color: softTerracotta,
              width: 2,
            ),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          labelStyle: const TextStyle(color: deepNavy),
          floatingLabelStyle: const TextStyle(color: deepNavy),
          hintStyle: const TextStyle(color: deepNavy),
          prefixIconColor: teal,
          suffixIconColor: deepNavy,
          filled: true,
          fillColor: white,
        ),

        // CARD
        cardTheme: CardThemeData(
          color: white,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          margin: const EdgeInsets.symmetric(
            vertical: 6,
            horizontal: 0,
          ),
        ),

        // SNACKBAR
        snackBarTheme: SnackBarThemeData(
          backgroundColor: deepNavy,
          contentTextStyle: const TextStyle(color: white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
          ),
          behavior: SnackBarBehavior.floating,
        ),

        dividerTheme: const DividerThemeData(
          color: lightGray,
          thickness: 1,
        ),

        // TEXT THEME GLOBAL
        textTheme: const TextTheme(
          displayLarge: TextStyle(color: deepNavy),
          displayMedium: TextStyle(color: deepNavy),
          displaySmall: TextStyle(color: deepNavy),

          headlineLarge: TextStyle(
            color: deepNavy,
            fontWeight: FontWeight.bold,
          ),
          headlineMedium: TextStyle(
            color: deepNavy,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
          headlineSmall: TextStyle(
            color: deepNavy,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),

          titleLarge: TextStyle(
            color: deepNavy,
            fontWeight: FontWeight.w600,
            fontSize: 18,
          ),
          titleMedium: TextStyle(
            color: deepNavy,
            fontWeight: FontWeight.w600,
          ),
          titleSmall: TextStyle(
            color: deepNavy,
            fontWeight: FontWeight.w600,
          ),

          bodyLarge: TextStyle(color: deepNavy),
          bodyMedium: TextStyle(color: deepNavy),
          bodySmall: TextStyle(
            color: deepNavy,
            fontSize: 12,
          ),

          labelLarge: TextStyle(color: deepNavy),
          labelMedium: TextStyle(color: deepNavy),
          labelSmall: TextStyle(color: deepNavy),
        ),
      );
}
