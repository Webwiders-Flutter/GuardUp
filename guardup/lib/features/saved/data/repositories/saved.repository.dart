import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/repositories/base.repository.dart';
import '../enums/saved_reference_type.enum.dart';
import '../models/saved.model.dart';
import '../models/saved_change.model.dart';

/// `public.saved`: bodyguards and companies a customer saved ("My Guards").
///
/// Reading "is this saved?" goes through the `is_saved` computed field on the
/// listing table (see `BodyguardRepository`), so this repository only writes.
/// Every successful write is broadcast on [changes].
class SavedRepository extends BaseSupabaseRepository<SavedModel> {
  SavedRepository(SupabaseClient client)
    : super(
        client: client,
        tableName: DatabaseTables.saved,
        fromJson: SavedModel.fromJson,
        entityName: 'saved item',
        searchFields: const [],
        primarySortColumn: JsonKeys.createdAt,
        primarySortAscending: false,
      );

  /// `saved_unique_customer_reference`.
  static const String _uniqueColumns =
      '${JsonKeys.customerId},${JsonKeys.referenceId},${JsonKeys.referenceType}';

  final _changes = StreamController<SavedChange>.broadcast();

  /// Saves / unsaves written by [toggleSave], for every open screen to sync.
  Stream<SavedChange> get changes => _changes.stream;

  /// Saves ([isSaved] `true`) or unsaves ([isSaved] `false`) [referenceId]
  /// for [customerId].
  ///
  /// [isSaved] is the target state, not a flip, so a repeated call (double
  /// tap, retry) is harmless: saving twice keeps one row, unsaving a missing
  /// row deletes nothing.
  Future<void> toggleSave({
    required String customerId,
    required String referenceId,
    required SavedReferenceType referenceType,
    required bool isSaved,
  }) async {
    if (isSaved) {
      await client
          .from(tableName)
          .upsert(
            {
              JsonKeys.customerId: customerId,
              JsonKeys.referenceId: referenceId,
              JsonKeys.referenceType: referenceType.apiValue,
            },
            onConflict: _uniqueColumns,
            ignoreDuplicates: true,
          );
    } else {
      await client
          .from(tableName)
          .delete()
          .eq(JsonKeys.customerId, customerId)
          .eq(JsonKeys.referenceId, referenceId)
          .eq(JsonKeys.referenceType, referenceType.apiValue);
    }

    _changes.add(
      SavedChange(
        referenceId: referenceId,
        referenceType: referenceType,
        isSaved: isSaved,
      ),
    );
  }
}
