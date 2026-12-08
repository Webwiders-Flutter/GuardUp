import 'package:freezed_annotation/freezed_annotation.dart';

part 'user_block.model.freezed.dart';
part 'user_block.model.g.dart';

/// A row of `public.user_blocks`: [blockerId] has blocked [blockedId].
@freezed
abstract class UserBlockModel with _$UserBlockModel {
  const factory UserBlockModel({
    required String id,
    required String blockerId,
    required String blockedId,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) = _UserBlockModel;

  factory UserBlockModel.fromJson(Map<String, dynamic> json) =>
      _$UserBlockModelFromJson(json);
}
