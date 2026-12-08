import 'package:freezed_annotation/freezed_annotation.dart';

part 'blocked_user.model.freezed.dart';
part 'blocked_user.model.g.dart';

/// A row of `get_my_blocked_users`: an account the signed-in user has blocked.
@freezed
abstract class BlockedUserModel with _$BlockedUserModel {
  const factory BlockedUserModel({
    required String userId,
    String? name,
    String? imageUrl,
    DateTime? blockedAt,
  }) = _BlockedUserModel;

  factory BlockedUserModel.fromJson(Map<String, dynamic> json) =>
      _$BlockedUserModelFromJson(json);
}
