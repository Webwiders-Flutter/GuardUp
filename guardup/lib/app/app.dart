import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
// ignore: depend_on_referenced_packages
import 'package:material_ui/material_ui.dart' as mui;

import '/app/gate/gate.dart';
import '/app/routes/app_router.dart';
import '/app/session/session_listener.dart';
import '/app/theme/app_theme.dart';
import '/features/settings/settings.dart';
import '/core/config/config.dart';
import '/core/di/injection_container.dart';
import '/core/services/location/address_search_service.dart';
import '/features/auth/auth.dart';
import '/features/customer/customer.dart';
import '/features/notifications/notifications.dart';
import '/gen/app_localizations.dart';
import '/gen/assets.gen.dart';
import '/shared/functionalities/connectivity/connectivity.dart';
import '/shared/functionalities/language/language.dart';
import '/shared/widgets/feedbacks/feedback.service.dart';
import '/features/services/services.dart';
import '/features/chat/bloc/unread_count/unread_message_count_cubit.dart';

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return RepositoryProvider<AddressSearchService>.value(
      value: sl<AddressSearchService>(),
      child: MultiBlocProvider(
        providers: [
          BlocProvider<AuthBloc>.value(value: sl<AuthBloc>()),
          BlocProvider<LanguageCubit>.value(value: sl<LanguageCubit>()),
          BlocProvider<ConnectivityCubit>.value(value: sl<ConnectivityCubit>()),
          BlocProvider<UnreadNotificationCountCubit>.value(
            value: sl<UnreadNotificationCountCubit>(),
          ),
          BlocProvider<UnreadMessageCountCubit>.value(
            value: sl<UnreadMessageCountCubit>(),
          ),
          BlocProvider<UserDeviceCubit>.value(value: sl<UserDeviceCubit>()),
          BlocProvider<AdminSettingsCubit>.value(
            value: sl<AdminSettingsCubit>(),
          ),
          BlocProvider<AppGateCubit>.value(value: sl<AppGateCubit>()),
          BlocProvider<CustomerLocationCubit>.value(
            value: sl<CustomerLocationCubit>(),
          ),
          BlocProvider<ServicesCatalogCubit>(
            create: (_) => sl<ServicesCatalogCubit>()..load(),
          ),
        ],
        child: BlocBuilder<LanguageCubit, LanguageState>(
          builder: (context, languageState) {
            return MaterialApp.router(
              title: AppEnvironment.config.appName,
              debugShowCheckedModeBanner: false,
              routerConfig: AppRouter.router,
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              locale: languageState.locale,
              themeMode: ThemeMode.system,
              scaffoldMessengerKey: FeedbackService.messengerKey,
              // localizationsDelegates: const [
              //   AppLocalizations.delegate,
              //   GlobalMaterialLocalizations.delegate,
              //   GlobalWidgetsLocalizations.delegate,
              //   GlobalCupertinoLocalizations.delegate,
              // ],
              // inside MaterialApp.router
              localizationsDelegates: const [
                AppLocalizations.delegate,
                mui.DefaultMaterialLocalizations.delegate, // add this
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              builder: (context, child) {
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Positioned.fill(
                      child: Image.asset(
                        Assets.images.background.path,
                        fit: BoxFit.cover,
                      ),
                    ),
                    SessionListener(
                      child: NotificationTapHandler(
                        child: AppGate(child: child ?? const SizedBox.shrink()),
                      ),
                    ),
                    const Align(
                      alignment: Alignment.topCenter,
                      child: NoInternetBanner(),
                    ),
                    const Align(
                      alignment: Alignment.topCenter,
                      child: ForegroundNotificationBanner(),
                    ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}
