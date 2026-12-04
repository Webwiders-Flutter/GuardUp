import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '/core/constants/app_constants.dart';

/// Extensions on [num] (covering [double] and [int]) for currency and number formatting.
extension NumberFormattingExtension on num {
  /// Formats this number into INR currency format (e.g. `₹ 28,000` or `₹ 2,45,000`).
  String get toInrAmount {
    final formatter = NumberFormat.currency(
      locale: 'en_IN',
      symbol: '${AppConstants.globalCurrency} ',
      decimalDigits: this is double && (this % 1 != 0) ? 2 : 0,
    );
    return formatter.format(this);
  }

  /// Formats this number into USD currency format (e.g. `$60` or `$60.50`).
  String get toUsd {
    final formatter = NumberFormat.currency(
      locale: 'en_US',
      symbol: '\$',
      decimalDigits: this is double && (this % 1 != 0) ? 2 : 0,
    );
    return formatter.format(this);
  }

  /// Rounded-down "social proof" count: `0`-`9` exact, then `10+`, `20+` …
  /// `90+`, `100+`, `150+` … `950+`, then `1k+`, `2k+` … (e.g. `37` becomes `30+`).
  String get toCountBucketText {
    final n = toInt();
    if (n < 10) return '${n < 0 ? 0 : n}';
    if (n < 100) return '${n ~/ 10 * 10}+';
    if (n < 1000) return '${n ~/ 50 * 50}+';
    return '${n ~/ 1000}k+';
  }

  /// Formats this number into percentage text (e.g. `20%` or `10%`).
  String get toPercentageText {
    final isWhole = this % 1 == 0;
    final value = isWhole ? toInt().toString() : toStringAsFixed(1);
    return '$value%';
  }

  /// Alias for [toPercentageText].
  String get percentageText => toPercentageText;

  /// Converts this amount in Rupees (e.g. 500.50) to integer paise (50050).
  int get toPaise => (this * 100).round();

  /// Converts this amount in paise (e.g. 50050) back to double Rupees (500.50).
  double get toRupees => this / 100.0;

  Radius get toRadius => Radius.circular(toDouble());

  BorderRadius get toBorderRadius => BorderRadius.circular(toDouble());
}
