import 'dart:async';
import 'dart:ui';

import 'package:flutter_bloc/flutter_bloc.dart';

import '/core/constants/app_local_storage_keys.dart';
import '/core/logger/app_logger.dart';
import '/core/services/local_storage/storage.dart';
import '../enums/language.enum.dart';
import 'language_state.dart';
import '/core/utils/json_converters/enum.jsonconverter.dart';

/// The app language, persisted in [LocalStorage]. [onLanguageChanged] receives
/// the new language's api value after a change is saved (DI wires it to the
/// device's push-notification language).
class LanguageCubit extends Cubit<LanguageState> {
  final LocalStorage _storage;
  final void Function(String languageCode) _onLanguageChanged;

  LanguageCubit({required this._storage, required this._onLanguageChanged})
    : super(const LanguageState(isLoading: true)) {
    loadSavedLanguage();
  }

  Future<void> loadSavedLanguage() async {
    try {
      final languageStr = await _storage.read<String>(
        AppLocalStorageKeys.language,
      );
      if (languageStr != null) {
        final language = LanguageType.values.parse(
          languageStr,
          defaultValue: LanguageType.english,
        );
        emit(state.copyWith(language: language, isLoading: false));
        return;
      }
    } catch (e, st) {
      AppLogger.w(
        'Failed to read the saved language: $e',
        tag: 'LanguageCubit',
        error: e,
        stackTrace: st,
      );
    }
    emit(state.copyWith(language: LanguageType.english, isLoading: false));
  }

  Future<void> changeLanguage(LanguageType language) async {
    if (state.language == language && !state.isLoading) return;
    emit(state.copyWith(language: language, isLoading: false));
    try {
      await _storage.write<String>(
        key: AppLocalStorageKeys.language,
        value: language.apiValue,
      );
      _onLanguageChanged(language.apiValue);
    } catch (e, st) {
      AppLogger.w(
        'Failed to save the language: $e',
        tag: 'LanguageCubit',
        error: e,
        stackTrace: st,
      );
    }
  }

  bool get isArabic => state.isArabic;
  bool get isEnglish => state.isEnglish;
  Locale get currentLocale => state.locale;
}
