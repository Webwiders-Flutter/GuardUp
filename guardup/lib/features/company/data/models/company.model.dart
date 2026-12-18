import 'package:freezed_annotation/freezed_annotation.dart';

import '/core/utils/json_converters/json_converters.dart';
import '/features/auth/data/enums/user_status.enum.dart';
import '/features/documents/data/models/user_document.model.dart';
import '../enums/business_type.enum.dart';

export '/core/extensions/company.extension.dart';

part 'company.model.freezed.dart';
part 'company.model.g.dart';

CompanyUserSummary? _userFromJson(dynamic json) =>
    EmbeddedParser.parseObject(json, CompanyUserSummary.fromJson);

List<UserDocumentModel>? _documentsFromJson(dynamic json) =>
    EmbeddedParser.parseList(json, UserDocumentModel.fromJson);

/// Company profile of a COMPANY account (`public.companies`, one per
/// account), 1:1 with the table. Account data (name, status, photo) stays on
/// `users`; [user] carries the embedded summary when the select includes it.
///
/// Display helpers live in `CompanyModelX` (core/extensions).
@freezed
abstract class CompanyModel with _$CompanyModel {
  const factory CompanyModel({
    required String id,
    String? userId,
    String? companyName,
    String? businessEmail,

    /// Stored as the `BusinessType` API value (`PVT_LTD`, …).
    @JsonKey(unknownEnumValue: JsonKey.nullForUndefinedEnumValue)
    BusinessType? companyType,
    @Default('+91') String companyPhoneCode,
    String? companyPhoneNumber,

    /// Years in operation.
    @NullableIntConverter() int? experienceYears,
    String? bio,
    String? address,

    /// IANA zone of the company location; advertisement dates are days on its
    /// clock. Set by the app from [latitude] and [longitude].
    String? timezone,
    @NullableDoubleConverter() double? latitude,
    @NullableDoubleConverter() double? longitude,
    @DoubleConverter() @Default(0.0) double rating,

    /// Reviews received (`companies.review_count`). Kept up to date by the
    /// database, so it is never written back.
    @JsonKey(includeToJson: false) @IntConverter() @Default(0) int reviewCount,
    @Default(false) bool isFeatured,
    DateTime? createdAt,
    DateTime? updatedAt,

    /// Computed field `account_status`: `users.status` of the company account.
    /// Readable by every role (customers cannot read [user]).
    @JsonKey(
      unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
      includeToJson: false,
    )
    UserStatus? accountStatus,

    /// Computed field `active_guards`: count of ACTIVE company-managed bodyguards.
    @IntConverter() @Default(0) @JsonKey(includeToJson: false) int activeGuards,

    /// Computed field `confirmed_bookings`: count of CONFIRMED + COMPLETED bookings.
    @IntConverter()
    @Default(0)
    @JsonKey(includeToJson: false)
    int confirmedBookings,

    /// `user:users!companies_user_id_fkey(...)` embed (see CompanyRepository).
    @JsonKey(fromJson: _userFromJson, includeToJson: false)
    CompanyUserSummary? user,

    /// `documents:listing_documents(...)` embed for company detail view.
    @JsonKey(fromJson: _documentsFromJson, includeToJson: false)
    List<UserDocumentModel>? documents,
  }) = _CompanyModel;

  factory CompanyModel.fromJson(Map<String, dynamic> json) =>
      _$CompanyModelFromJson(json);
}

/// The few `users` columns embedded with a company.
@freezed
abstract class CompanyUserSummary with _$CompanyUserSummary {
  const factory CompanyUserSummary({
    required String id,
    @Default('') String name,
    @Default(UserStatus.incomplete)
    @JsonKey(unknownEnumValue: UserStatus.incomplete)
    UserStatus status,
    String? profileImageUrl,
  }) = _CompanyUserSummary;

  factory CompanyUserSummary.fromJson(Map<String, dynamic> json) =>
      _$CompanyUserSummaryFromJson(json);
}
