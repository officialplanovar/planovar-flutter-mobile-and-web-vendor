import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'core/api/token_store.dart';
import 'core/services/push_service.dart';
import 'core/locale/locale_cubit.dart';
import 'l10n/app_localizations.dart';
import 'core/router/app_routes.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_cubit.dart';
import 'core/router/router.dart';
import 'core/utils/deep_link_auth.dart';
import 'core/utils/oauth_redirect.dart';
import 'features/auth/bloc/auth_bloc.dart';
import 'features/setup/bloc/setup_cubit.dart';
import 'features/listings/bloc/listings_cubit.dart';
import 'features/orders/bloc/orders_cubit.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Firebase Cloud Messaging (mobile only). Guarded so the app still boots —
  // including `flutter build web` — when the Firebase config files
  // (google-services.json / GoogleService-Info.plist) have not been added yet.
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    try {
      await Firebase.initializeApp();
      await PushService.instance.init();
    } catch (_) {
      // Firebase not configured yet — push disabled, app runs normally.
    }
  }
  // Google sign-in return trip. Web: the token relay appends the bearer token
  // to the app URL — capture it before boot, then scrub it from the address
  // bar. Native: the relay redirects to the planovarvendor:// deep link —
  // capture the cold-start token here (warm links handled in the app state).
  if (kIsWeb) {
    final relayToken = Uri.base.queryParameters['planovar_token'];
    if (relayToken != null && relayToken.isNotEmpty) {
      await TokenStore().save(relayToken);
      clearOAuthParams();
    }
  } else {
    final token = await DeepLinkAuth().initialToken();
    if (token != null) await TokenStore().save(token);
  }
  final themeCubit = ThemeCubit();
  await themeCubit.load();
  final localeCubit = LocaleCubit();
  await localeCubit.load();
  runApp(PlanovarVendorApp(themeCubit: themeCubit, localeCubit: localeCubit));
}

class PlanovarVendorApp extends StatefulWidget {
  final ThemeCubit themeCubit;
  final LocaleCubit localeCubit;

  const PlanovarVendorApp(
      {super.key, required this.themeCubit, required this.localeCubit});

  @override
  State<PlanovarVendorApp> createState() => _PlanovarVendorAppState();
}

class _PlanovarVendorAppState extends State<PlanovarVendorApp> {
  late final _router = createRouter();

  @override
  void initState() {
    super.initState();
    // Warm-start OAuth deep links (app already running): store the relayed
    // token and bounce through splash so the session check re-runs.
    if (!kIsWeb) {
      DeepLinkAuth().listen((token) async {
        await TokenStore().save(token);
        if (mounted) _router.go(AppRoutes.splash);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider<ThemeCubit>.value(value: widget.themeCubit),
        BlocProvider<LocaleCubit>.value(value: widget.localeCubit),
        BlocProvider<AuthBloc>(create: (_) => AuthBloc()),
        BlocProvider<SetupCubit>(create: (_) => SetupCubit()),
        BlocProvider<ListingsCubit>(create: (_) => ListingsCubit()),
        BlocProvider<OrdersCubit>(create: (_) => OrdersCubit()),
      ],
      child: BlocBuilder<ThemeCubit, ThemeMode>(
        bloc: widget.themeCubit,
        builder: (context, themeMode) {
          return BlocBuilder<LocaleCubit, Locale>(
            bloc: widget.localeCubit,
            builder: (context, locale) {
              return MaterialApp.router(
                title: 'Planovar Vendor',
                debugShowCheckedModeBanner: false,
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: themeMode,
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                routerConfig: _router,
              );
            },
          );
        },
      ),
    );
  }
}
