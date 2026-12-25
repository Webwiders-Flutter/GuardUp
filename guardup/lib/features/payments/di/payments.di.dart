import 'package:get_it/get_it.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '/features/auth/bloc/auth_bloc.dart';
import '/features/auth/bloc/auth_event.dart';
import '/features/auth/data/enums/user_role.enum.dart';
import '/features/auth/data/repositories/auth.repository.dart';
import '/features/auth/data/repositories/user.repository.dart';
import '/features/settings/bloc/admin_settings_cubit.dart';
import '../bloc/bank_accounts/bank_accounts_bloc.dart';
import '../bloc/membership_plans/membership_plans_bloc.dart';
import '../bloc/registration_fee/registration_fee_bloc.dart';
import '../bloc/transactions/transactions_bloc.dart';
import '../bloc/wallet_balance/wallet_balance_cubit.dart';
import '../bloc/withdrawals/withdrawal_request_cubit.dart';
import '../bloc/withdrawals/withdrawals_bloc.dart';
import '../data/repositories/bank_account.repository.dart';
import '../data/repositories/membership_plan.repository.dart';
import '../data/repositories/user_membership.repository.dart';
import '../data/repositories/transaction.repository.dart';
import '../data/repositories/withdrawal.repository.dart';
import '../data/services/payment.service.dart';
import '../data/services/stripe_payment_gateway.service.dart';

void registerPaymentsDependencies(GetIt sl) {
  sl.registerLazySingleton<BankAccountRepository>(
    () => BankAccountRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<MembershipPlanRepository>(
    () => MembershipPlanRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<TransactionRepository>(
    () => TransactionRepository(sl<SupabaseClient>()),
  );
  sl.registerLazySingleton<WithdrawalRepository>(
    () => WithdrawalRepository(sl<SupabaseClient>()),
  );
  sl.registerFactory<WithdrawalsBloc>(
    () => WithdrawalsBloc(sl<WithdrawalRepository>()),
  );
  sl.registerFactory<WithdrawalRequestCubit>(
    () => WithdrawalRequestCubit(sl<WithdrawalRepository>()),
  );
  // Which gateway takes each kind of payment: change it here only.
  sl.registerLazySingleton<PaymentService>(() {
    final stripe = StripePaymentGateway(sl<SupabaseClient>());
    return PaymentService(
      registration: stripe,
      promotion: stripe,
      booking: stripe,
      membership: stripe,
    );
  });
  sl.registerFactory<BankAccountsBloc>(
    () => BankAccountsBloc(
      sl<BankAccountRepository>(),
      getUserId: () => sl<AuthRepository>().currentUserId,
    ),
  );
  sl.registerFactory<TransactionsBloc>(
    () => TransactionsBloc(
      sl<TransactionRepository>(),
      getUserId: () => sl<AuthRepository>().currentUserId,
      getShowAds: () => sl<AdminSettingsCubit>().settings.showCompanyAd,
      showAdsChanges: sl<AdminSettingsCubit>().showCompanyAdChanges,
    ),
  );
  sl.registerFactory<WalletBalanceCubit>(
    () => WalletBalanceCubit(
      sl<TransactionRepository>(),
      getUserId: () => sl<AuthRepository>().currentUserId,
    ),
  );
  sl.registerLazySingleton<UserMembershipRepository>(
    () => UserMembershipRepository(sl<SupabaseClient>()),
  );
  sl.registerFactory<MembershipPlansBloc>(
    () => MembershipPlansBloc(
      sl<MembershipPlanRepository>(),
      sl<UserMembershipRepository>(),
      sl<PaymentService>(),
    ),
  );
  sl.registerFactoryParam<RegistrationFeeBloc, UserRole, void>(
    (role, _) => RegistrationFeeBloc(
      adminSettingsCubit: sl<AdminSettingsCubit>(),
      userRepository: sl<UserRepository>(),
      paymentService: sl<PaymentService>(),
      role: role,
      getCurrentUserId: () => sl<AuthRepository>().currentUserId,
      onPaymentRecorded: () {
        if (sl.isRegistered<AuthBloc>()) {
          sl<AuthBloc>().add(const AuthProfileRefreshRequested());
        }
      },
    ),
  );
}
