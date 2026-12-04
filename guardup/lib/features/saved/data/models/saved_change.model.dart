import 'package:equatable/equatable.dart';

import '../enums/saved_reference_type.enum.dart';

/// A save / unsave that [SavedRepository.toggleSave] wrote, broadcast on
/// `SavedRepository.changes` so every open list and detail screen can update
/// its heart without reloading.
final class SavedChange extends Equatable {
  const SavedChange({
    required this.referenceId,
    required this.referenceType,
    required this.isSaved,
  });

  final String referenceId;
  final SavedReferenceType referenceType;

  /// The state after the write.
  final bool isSaved;

  @override
  List<Object?> get props => [referenceId, referenceType, isSaved];
}
