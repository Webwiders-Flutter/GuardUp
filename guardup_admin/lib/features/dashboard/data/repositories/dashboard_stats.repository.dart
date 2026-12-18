import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/core/constants/api/database_tables.dart';
import '/core/constants/api/json_keys.dart';
import '/core/logger/app_logger.dart';
import '/features/bookings/data/enums/booking_status.enum.dart';
import '/features/dashboard/data/models/dashboard_booking_stats.model.dart';
import '/features/dashboard/data/models/dashboard_promotion_stats.model.dart';
import '/features/dashboard/data/models/dashboard_transaction_stats.model.dart';
import '/features/dashboard/data/models/dashboard_user_stats.model.dart';
import '/features/promotions/data/enums/promotion_status.enum.dart';
import '/features/promotions/presentation/models/promotion.filter_chips.dart';
import '/features/transactions/data/enums/transaction_reason.enum.dart';
import '/features/transactions/data/enums/transaction_status.enum.dart';
import '/features/users/data/enums/user_role.enum.dart';
import '/features/users/data/enums/user_status.enum.dart';
import '/shared/widgets/dashboard/models/dashboard_stats_models.dart';

abstract interface class IDashboardStatsRepository {
  Future<DashboardUserStats> getUserStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
    UserRoleType? role,
    UserStatus? status,
  });

  Future<DashboardBookingStats> getBookingStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
  });

  Future<DashboardPromotionStats> getPromotionStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
  });

  Future<DashboardTransactionStats> getTransactionStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
    TransactionStatus? status,
  });
}

/// Repository responsible for querying aggregated dashboard metrics and distribution statistics.
final class DashboardStatsRepository implements IDashboardStatsRepository {
  final SupabaseClient _client;

  const DashboardStatsRepository(this._client);

  @override
  Future<DashboardUserStats> getUserStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
    UserRoleType? role,
    UserStatus? status,
  }) async {
    try {
      var query = _client
          .from(DatabaseTables.users)
          .select(
            '${JsonKeys.role}, ${JsonKeys.registrationStatus}, ${JsonKeys.createdAt}',
          );

      // Negate admin and sub-admin roles from platform user stats
      query = query
          .neq(JsonKeys.role, UserRoleType.admin.apiValue)
          .neq(JsonKeys.role, UserRoleType.subadmin.apiValue);

      // Negate deleted users and incomplete profiles
      query = query
          .neq(JsonKeys.registrationStatus, UserStatus.deleted.apiValue)
          .neq(JsonKeys.registrationStatus, UserStatus.incomplete.apiValue);

      if (role != null && !role.isAdmin) {
        query = query.eq(JsonKeys.role, role.apiValue);
      }
      if (status != null) {
        query = query.eq(JsonKeys.registrationStatus, status.apiValue);
      }

      // Date filtering
      DateTime? start;
      DateTime? end;

      if (option == DateFilterOption.custom && customRange != null) {
        start = customRange.start;
        end = customRange.end;
      } else {
        final range = option.getRange();
        start = range.start;
        end = range.end;
      }

      if (start != null) {
        query = query.gte(JsonKeys.createdAt, start.toIso8601String());
      }
      if (end != null) {
        query = query.lte(JsonKeys.createdAt, end.toIso8601String());
      }

      // Company bodyguards query from public.bodyguards
      // (company-managed bodyguards have user_id IS NULL and company_id IS NOT NULL)
      var companyGuardsQuery = _client
          .from(DatabaseTables.bodyguards)
          .select('${JsonKeys.registrationStatus}, ${JsonKeys.createdAt}')
          .isFilter(JsonKeys.userId, null)
          .neq(JsonKeys.registrationStatus, UserStatus.deleted.apiValue)
          .neq(JsonKeys.registrationStatus, UserStatus.incomplete.apiValue);

      if (status != null) {
        companyGuardsQuery = companyGuardsQuery.eq(
          JsonKeys.registrationStatus,
          status.apiValue,
        );
      }
      if (start != null) {
        companyGuardsQuery = companyGuardsQuery.gte(
          JsonKeys.createdAt,
          start.toIso8601String(),
        );
      }
      if (end != null) {
        companyGuardsQuery = companyGuardsQuery.lte(
          JsonKeys.createdAt,
          end.toIso8601String(),
        );
      }

      final List<dynamic> rows;
      final List<dynamic> companyGuardRows;

      if (role == null) {
        final results = await Future.wait([query, companyGuardsQuery]);
        rows = results[0] as List<dynamic>;
        companyGuardRows = results[1] as List<dynamic>;
      } else {
        final response = await query;
        rows = response as List<dynamic>;
        companyGuardRows = const [];
      }

      if (rows.isEmpty && companyGuardRows.isEmpty) {
        return const DashboardUserStats.zero();
      }

      var active = 0;
      var pending = 0;
      var approvalPending = 0;
      var rejected = 0;
      var blocked = 0;
      var deleted = 0;

      var customers = 0;
      var guards = 0;
      var companies = 0;
      var companyGuards = 0;

      for (final row in rows) {
        final map = row as Map<String, dynamic>;
        final rawRole = map[JsonKeys.role]?.toString();
        final rawStatus = map[JsonKeys.registrationStatus]?.toString();

        if (UserRoleType.fromApi(rawRole)?.isStaff ?? false) {
          continue;
        }

        final parsedStatus = UserStatus.fromApi(rawStatus);
        switch (parsedStatus) {
          case UserStatus.active:
            active++;
            break;
          case UserStatus.approvalPending:
            approvalPending++;
            break;
          case UserStatus.rejected:
            rejected++;
            break;
          case UserStatus.incomplete:
            pending++;
            break;
          case UserStatus.blocked:
            blocked++;
            break;
          case UserStatus.deleted:
            deleted++;
            break;
          case null:
            break;
        }

        final parsedRole = UserRoleType.fromApi(rawRole);
        switch (parsedRole) {
          case UserRoleType.customer:
            customers++;
            break;
          case UserRoleType.guard:
            guards++;
            break;
          case UserRoleType.company:
            companies++;
            break;
          case UserRoleType.admin:
          case UserRoleType.subadmin:
          case null:
            break;
        }
      }

      for (final row in companyGuardRows) {
        final map = row as Map<String, dynamic>;
        final rawStatus = map[JsonKeys.registrationStatus]?.toString();
        final parsedStatus = UserStatus.fromApi(rawStatus);
        switch (parsedStatus) {
          case UserStatus.active:
            active++;
            break;
          case UserStatus.approvalPending:
            approvalPending++;
            break;
          case UserStatus.rejected:
            rejected++;
            break;
          case UserStatus.incomplete:
            pending++;
            break;
          case UserStatus.blocked:
            blocked++;
            break;
          case UserStatus.deleted:
            deleted++;
            break;
          case null:
            break;
        }
        companyGuards++;
      }

      final totalPlatformUsers = customers + guards + companies + companyGuards;

      return DashboardUserStats(
        totalUsers: totalPlatformUsers,
        activeUsers: active,
        pendingUsers: pending,
        approvalPendingUsers: approvalPending,
        rejectedUsers: rejected,
        blockedUsers: blocked,
        deletedUsers: deleted,
        customerCount: customers,
        guardCount: guards,
        companyCount: companies,
        companyGuardCount: companyGuards,
        adminCount: 0,
        activeTrend: 0.0,
        pendingTrend: 0.0,
        blockedTrend: 0.0,
      );
    } catch (e, st) {
      AppLogger.e(
        'Failed to fetch user stats from Supabase',
        error: e,
        stackTrace: st,
      );
      return const DashboardUserStats.zero();
    }
  }

  /// Counts bookings per status, created within the selected date range.
  @override
  Future<DashboardBookingStats> getBookingStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
  }) async {
    try {
      final range = option == DateFilterOption.custom && customRange != null
          ? (start: customRange.start, end: customRange.end)
          : option.getRange();

      var query = _client.from(DatabaseTables.bookings).select(JsonKeys.status);
      if (range.start != null) {
        query = query.gte(JsonKeys.createdAt, range.start!.toIso8601String());
      }
      if (range.end != null) {
        query = query.lte(JsonKeys.createdAt, range.end!.toIso8601String());
      }

      final counts = <BookingStatus, int>{};
      for (final row in await query) {
        final status = BookingStatus.fromApi(row[JsonKeys.status]?.toString());
        if (status != null) counts[status] = (counts[status] ?? 0) + 1;
      }
      return DashboardBookingStats(countByStatus: counts);
    } catch (e, st) {
      AppLogger.e(
        'Failed to fetch booking stats from Supabase',
        error: e,
        stackTrace: st,
      );
      return const DashboardBookingStats.zero();
    }
  }

  /// Counts ads created within the selected date range, grouped like the chips
  /// of the ads listing.
  @override
  Future<DashboardPromotionStats> getPromotionStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
  }) async {
    try {
      final range = option == DateFilterOption.custom && customRange != null
          ? (start: customRange.start, end: customRange.end)
          : option.getRange();

      var query = _client
          .from(DatabaseTables.promotions)
          .select('${JsonKeys.status}, ${JsonKeys.endDate}');
      if (range.start != null) {
        query = query.gte(JsonKeys.createdAt, range.start!.toIso8601String());
      }
      if (range.end != null) {
        query = query.lte(JsonKeys.createdAt, range.end!.toIso8601String());
      }

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final counts = <PromotionChipFilter, int>{};
      for (final row in await query) {
        final status = PromotionStatus.fromApi(
          row[JsonKeys.status]?.toString(),
        );
        final endDate = DateTime.tryParse('${row[JsonKeys.endDate]}');
        if (status == null || endDate == null) continue;

        // Same rule as the listing: a suspended ad never counts as expired.
        final expired = !status.isBlocked && endDate.isBefore(today);
        final PromotionChipFilter filter = (
          status: expired ? null : status,
          expired: expired,
        );
        counts[filter] = (counts[filter] ?? 0) + 1;
      }
      return DashboardPromotionStats(countByFilter: counts);
    } catch (e, st) {
      AppLogger.e(
        'Failed to fetch advertisement stats from Supabase',
        error: e,
        stackTrace: st,
      );
      return const DashboardPromotionStats.zero();
    }
  }

  /// Totals and counts of transactions within the selected date range,
  /// optionally filtered by [status].
  @override
  Future<DashboardTransactionStats> getTransactionStats({
    required DateFilterOption option,
    DateTimeRange? customRange,
    TransactionStatus? status,
  }) async {
    try {
      final range = option == DateFilterOption.custom && customRange != null
          ? (start: customRange.start, end: customRange.end)
          : option.getRange();

      var query = _client
          .from(DatabaseTables.transactions)
          .select('${JsonKeys.amount}, ${JsonKeys.reason}');

      if (range.start != null) {
        query = query.gte(JsonKeys.createdAt, range.start!.toIso8601String());
      }
      if (range.end != null) {
        query = query.lte(JsonKeys.createdAt, range.end!.toIso8601String());
      }
      if (status != null) {
        query = query.eq(JsonKeys.status, status.apiValue);
      }

      final amountByReason = <TransactionReason, double>{};
      final countByReason = <TransactionReason, int>{};

      for (final row in await query) {
        final txReason =
            TransactionReason.fromApi(row[JsonKeys.reason]?.toString()) ??
            TransactionReason.other;
        final amount = (row[JsonKeys.amount] as num?)?.toDouble() ?? 0.0;
        amountByReason[txReason] = (amountByReason[txReason] ?? 0.0) + amount;
        countByReason[txReason] = (countByReason[txReason] ?? 0) + 1;
      }

      return DashboardTransactionStats(
        amountByReason: amountByReason,
        countByReason: countByReason,
      );
    } catch (e, st) {
      AppLogger.e(
        'Failed to fetch transaction stats from Supabase',
        error: e,
        stackTrace: st,
      );
      return const DashboardTransactionStats.zero();
    }
  }
}
