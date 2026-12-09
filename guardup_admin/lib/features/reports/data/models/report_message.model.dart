import 'package:freezed_annotation/freezed_annotation.dart';

part 'report_message.model.freezed.dart';
part 'report_message.model.g.dart';

/// A chat message shown to the admin: copied with a report
/// (`user_report_messages`) or read from the live chat (`messages`).
@freezed
abstract class ReportMessageModel with _$ReportMessageModel {
  const factory ReportMessageModel({
    required String messageId,
    required String senderId,
    String? message,

    /// Path of an image or file in the private `chat` bucket.
    String? attachmentUrl,

    /// Name the sender picked for a file; null for an image.
    String? attachmentName,

    /// Point of a shared location; [message] is its address.
    double? latitude,
    double? longitude,
    required DateTime sentAt,
  }) = _ReportMessageModel;

  factory ReportMessageModel.fromJson(Map<String, dynamic> json) =>
      _$ReportMessageModelFromJson(json);
}
