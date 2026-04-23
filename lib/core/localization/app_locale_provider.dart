import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class AppLocaleController extends StateNotifier<Locale> {
  AppLocaleController() : super(const Locale('en'));

  void setEnglish() => state = const Locale('en');
  void setHindi() => state = const Locale('hi');
  void setLocale(Locale locale) => state = locale;
}

final appLocaleProvider = StateNotifierProvider<AppLocaleController, Locale>((ref) {
  return AppLocaleController();
});
