import 'package:flutter_riverpod/flutter_riverpod.dart';

import '/core/providers/supabase/supabase.provider.dart';
import '/shared/states/pagination.state.dart';
import '../data/models/admin_role.model.dart';
import '../data/models/admin_session.model.dart';
import '../data/models/sub_admin.model.dart';
import '../data/repositories/admin_role.repository.dart';
import '../data/repositories/admin_session.repository.dart';
import '../data/repositories/sub_admin.repository.dart';
import '../presentation/controllers/admin_role.controller.dart';
import '../presentation/controllers/admin_session.controller.dart';
import '../presentation/controllers/sub_admin.controller.dart';

final adminSessionRepositoryProvider = Provider<AdminSessionRepository>(
  (ref) => AdminSessionRepository(ref.watch(supabaseClientProvider)),
);

final adminRoleRepositoryProvider = Provider<AdminRoleRepository>(
  (ref) => AdminRoleRepository(ref.watch(supabaseClientProvider)),
);

final subAdminRepositoryProvider = Provider<SubAdminRepository>(
  (ref) => SubAdminRepository(ref.watch(supabaseClientProvider)),
);

/// The signed-in admin's role and permissions; `null` when signed out.
final adminSessionControllerProvider =
    AsyncNotifierProvider<AdminSessionController, AdminSession?>(
      AdminSessionController.new,
    );

final adminRoleControllerProvider =
    AsyncNotifierProvider<AdminRoleController, List<AdminRole>>(
      AdminRoleController.new,
    );

final subAdminControllerProvider =
    AsyncNotifierProvider<SubAdminController, PaginationState<SubAdmin>>(
      SubAdminController.new,
    );
