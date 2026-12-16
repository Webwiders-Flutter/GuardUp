import '/features/settings/data/models/admin_settings.model.dart';
import '/core/extensions/availability.extension.dart';
import '/features/auth/data/enums/user_status.enum.dart';
import '/features/body_guard/data/enums/bodyguard_availability_status.enum.dart';
import '/features/body_guard/data/models/body_guard.model.dart';

/// Display helpers for [BodyGuardModel] (kept off the model, per the
/// no-model-getters rule).
extension BodyGuardModelX on BodyGuardModel {
  String get displayName => name.isNotEmpty ? name : 'Bodyguard';

  String get displayAvatar => profileImageUrl ?? '';

  /// Names of the first two services the guard offers.
  List<String> get serviceTags => [
    for (final service in (services ?? const []).take(2))
      if (service.name.trim().isNotEmpty) service.name.trim(),
  ];

  /// One line about the guard: the bio, else the services offered, else the
  /// qualifications. `null` when the guard has none of them.
  String? get specializationLine {
    if (bio.trim().isNotEmpty) return bio.trim();
    final tags = serviceTags;
    if (tags.isNotEmpty) return tags.join(', ');
    final qualification = qualifications?.trim() ?? '';
    return qualification.isEmpty ? null : qualification;
  }

  String get location =>
      (address?.isNotEmpty == true) ? address! : 'Location not set';

  /// Today's availability, evaluated from [BodyGuardModel.availabilities],
  /// falling back to the admin's default hours when none are set.
  /// [BodyguardAvailabilityStatus.notSet] only when the schedule was not loaded.
  BodyguardAvailabilityStatus availabilityStatusWith(
    AdminSettingsModel settings,
  ) => availabilities == null
      ? BodyguardAvailabilityStatus.notSet
      : availabilities
            .withDefaultHours(
              settings.defaultStartHour,
              settings.defaultEndHour,
            )
            .evaluateAvailabilityStatus();

  bool get isVerified => status == UserStatus.active;
}
