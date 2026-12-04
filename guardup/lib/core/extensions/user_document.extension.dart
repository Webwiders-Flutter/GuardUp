import '/features/body_guard/data/enums/document_status.enum.dart';
import '/features/documents/data/models/user_document.model.dart';

/// Severity of document expiry / resubmission across an owner's documents.
enum DocumentExpiryAlertLevel {
  /// No documents are expired, expiring soon, or awaiting resubmission review.
  none,

  /// Resubmitted document(s) are under admin review.
  resubmitted,

  /// At least one document is within `remindBeforeDays` of expiry (not expired yet).
  expiringSoon,

  /// At least one document has already passed its `validTill` date.
  expired,

  /// At least one resubmitted document was rejected and needs re-upload.
  resubmitRejected,
}

/// Summary of expired / expiring documents for banner display.
typedef DocumentExpiryAlert = ({DocumentExpiryAlertLevel level, int count});

/// Validity and resubmission helpers for [UserDocumentModel].
extension UserDocumentX on UserDocumentModel {
  /// Whether this document's `validTill` date is strictly before today.
  bool isExpired({DateTime? now}) {
    if (isLifetime || validTill == null) return false;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final expiry = DateTime(validTill!.year, validTill!.month, validTill!.day);
    return today.isAfter(expiry);
  }

  /// Whether this document is not yet expired, but within [remindBeforeDays]
  /// of `validTill`.
  bool isAboutToExpire({required int remindBeforeDays, DateTime? now}) =>
      !isExpired(now: now) &&
      isExpiringOrExpired(remindBeforeDays: remindBeforeDays, now: now);

  /// Whether this document is expired or within [remindBeforeDays] of expiry.
  ///
  /// Lifetime documents (`isLifetime == true`) and documents without
  /// `validTill` do not trigger expiry-based resubmission.
  bool isExpiringOrExpired({required int remindBeforeDays, DateTime? now}) {
    if (isLifetime || validTill == null) return false;
    final current = now ?? DateTime.now();
    final today = DateTime(current.year, current.month, current.day);
    final expiry = DateTime(validTill!.year, validTill!.month, validTill!.day);
    final remindFrom = expiry.subtract(
      Duration(days: remindBeforeDays < 0 ? 0 : remindBeforeDays),
    );
    return !today.isBefore(remindFrom);
  }

  /// Whether the user can re-upload / resubmit this document (rejected, or
  /// expired / within [remindBeforeDays] of expiry).
  bool canResubmit({required int remindBeforeDays, DateTime? now}) =>
      status == DocumentStatus.rejected ||
      status == DocumentStatus.resubmitRejected ||
      isExpiringOrExpired(remindBeforeDays: remindBeforeDays, now: now);
}

/// Aggregated expiry and resubmission alert helper across an owner's documents.
extension UserDocumentListX on Iterable<UserDocumentModel> {
  /// Computes the highest-severity alert across this collection:
  /// `resubmitRejected` > `expired` > `expiringSoon` > `resubmitted` > `none`.
  DocumentExpiryAlert expiryAlert({
    required int remindBeforeDays,
    DateTime? now,
  }) {
    var resubmitRejectedCount = 0;
    var expiredCount = 0;
    var expiringCount = 0;
    var resubmittedCount = 0;
    for (final doc in this) {
      if (doc.status == DocumentStatus.resubmitRejected) {
        resubmitRejectedCount++;
      } else if (doc.status == DocumentStatus.resubmitted) {
        resubmittedCount++;
      } else if (doc.isExpired(now: now)) {
        expiredCount++;
      } else if (doc.isAboutToExpire(
        remindBeforeDays: remindBeforeDays,
        now: now,
      )) {
        expiringCount++;
      }
    }
    if (resubmitRejectedCount > 0) {
      return (
        level: DocumentExpiryAlertLevel.resubmitRejected,
        count: resubmitRejectedCount,
      );
    }
    if (expiredCount > 0) {
      return (level: DocumentExpiryAlertLevel.expired, count: expiredCount);
    }
    if (expiringCount > 0) {
      return (
        level: DocumentExpiryAlertLevel.expiringSoon,
        count: expiringCount,
      );
    }
    if (resubmittedCount > 0) {
      return (
        level: DocumentExpiryAlertLevel.resubmitted,
        count: resubmittedCount,
      );
    }
    return (level: DocumentExpiryAlertLevel.none, count: 0);
  }
}
