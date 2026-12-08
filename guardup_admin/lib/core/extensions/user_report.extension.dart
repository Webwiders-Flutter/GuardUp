import '/core/extensions/string.extension.dart';
import '/features/users/data/models/user_model.dart';

/// Display helpers for a party of a report.
extension ReportPartyDisplay on UserModel? {
  /// The company name for a company account, otherwise the person's name.
  String get reportName {
    final user = this;
    if (user == null) return 'Deleted account';
    final company = user.company?.companyName ?? '';
    if (user.role.isCompany && company.isNotBlank) return company;
    return user.name.isNotBlank ? user.name : user.email;
  }
}
