final class ApiEndpoints {
  ApiEndpoints._();

  /// Edge Function answering Ask GuardUp questions.
  static const String askGuardUp = 'ask-guardup';

  /// Edge Function that creates and manages sub-admin accounts (super admin
  /// only). See documentation/admin_roles_and_permissions.md.
  static const String manageSubAdmin = 'manage-subadmin';
}
