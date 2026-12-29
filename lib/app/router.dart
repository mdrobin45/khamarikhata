import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/domain.dart';
import '../features/batches/batch_detail_screen.dart';
import '../features/batches/batches_screen.dart';
import '../features/batches/new_batch_screen.dart';
import '../features/daily_log/daily_entry_screen.dart';
import '../features/finance/accounts_screen.dart';
import '../features/finance/add_expense_screen.dart';
import '../features/finance/add_income_screen.dart';
import '../features/home/home_screen.dart';
import '../features/home/main_shell.dart';
import '../features/onboarding/onboarding_screens.dart';
import '../features/onboarding/welcome_screen.dart';
import '../features/hatchery/hatch_detail_screen.dart';
import '../features/hatchery/hatch_list_screen.dart';
import '../features/hatchery/new_hatch_screen.dart';
import '../features/reports/reports_screen.dart';
import '../features/home/notifications_screen.dart';
import '../features/settings/farm_edit_screens.dart';
import '../features/settings/settings_screen.dart';
import '../features/stock/egg_stock_screen.dart';
import '../features/stock/feed_stock_screen.dart';
import '../features/vaccines/vaccines_screen.dart';
import '../state/providers.dart';

/// Route paths in one place.
class Routes {
  Routes._();
  static const welcome = '/welcome';
  static const farmInfo = '/onboarding/farm';
  static const birdTypes = '/onboarding/birds';
  static const business = '/onboarding/business';
  static const onboardDone = '/onboarding/done';

  static const home = '/home';
  static const batches = '/batches';
  static const accounts = '/accounts';
  static const more = '/more';

  static const newBatch = '/batch/new';

  /// New batch pre-filled with the chicks of a finished hatch.
  static String newBatchFromHatch(String hatchId) =>
      Uri(path: newBatch, queryParameters: {'hatch': hatchId}).toString();

  static const hatchery = '/hatchery';
  static const newHatch = '/hatch/new';
  static String hatch(String id) => '/hatch/$id';
  static String batch(String id) => '/batch/$id';

  static String daily({String? batchId, DateTime? date}) => Uri(path: '/daily', queryParameters: {
        if (batchId != null) 'batch': batchId,
        if (date != null) 'date': date.toIso8601String().substring(0, 10),
      }).toString();

  static String expense({String? batchId, ExpenseCategory? category}) =>
      Uri(path: '/expense/new', queryParameters: {
        if (batchId != null) 'batch': batchId,
        if (category != null) 'category': category.code,
      }).toString();

  static const reports = '/reports';
  static const notifications = '/notifications';
  static const editFarm = '/settings/farm';
  static const editBirds = '/settings/birds';
  static const editBusiness = '/settings/business';
  static const eggStock = '/stock/eggs';
  static const feedStock = '/stock/feed';

  static String income({String? batchId, IncomeCategory? category}) =>
      Uri(path: '/income/new', queryParameters: {
        if (batchId != null) 'batch': batchId,
        if (category != null) 'category': category.code,
      }).toString();

  static String vaccines({String? batchId, bool medication = false}) =>
      Uri(path: '/vaccines', queryParameters: {
        if (batchId != null) 'batch': batchId,
        if (medication) 'tab': 'med',
      }).toString();
}

final _rootKey = GlobalKey<NavigatorState>();

GoRouter buildRouter(Session session) {
  return GoRouter(
    navigatorKey: _rootKey,
    initialLocation: Routes.home,
    refreshListenable: session,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      final inOnboarding = loc == Routes.welcome || loc.startsWith('/onboarding');
      if (!session.onboarded) {
        if (session.mode == LoginMode.none && loc != Routes.welcome) return Routes.welcome;
        if (session.mode != LoginMode.none && !inOnboarding) return Routes.farmInfo;
        return null;
      }
      // Finished onboarding: keep users out of the welcome flow, except the
      // "done" screen they see right after finishing.
      if (loc == Routes.welcome || (inOnboarding && loc != Routes.onboardDone)) {
        return Routes.home;
      }
      return null;
    },
    routes: [
      GoRoute(path: Routes.welcome, builder: (_, __) => const WelcomeScreen()),
      GoRoute(path: Routes.farmInfo, builder: (_, __) => const FarmInfoScreen()),
      GoRoute(path: Routes.birdTypes, builder: (_, __) => const BirdTypesScreen()),
      GoRoute(path: Routes.business, builder: (_, __) => const BusinessTypeScreen()),
      GoRoute(path: Routes.onboardDone, builder: (_, __) => const OnboardDoneScreen()),

      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => MainShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.home, builder: (_, __) => const HomeScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.batches, builder: (_, __) => const BatchesScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.accounts, builder: (_, __) => const AccountsScreen()),
          ]),
          StatefulShellBranch(routes: [
            GoRoute(path: Routes.more, builder: (_, __) => const SettingsScreen()),
          ]),
        ],
      ),

      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.newBatch,
        builder: (_, state) => NewBatchScreen(
          fromHatchId: state.uri.queryParameters['hatch'],
          initialType: state.uri.queryParameters['type'] == null
              ? null
              : BirdType.fromCode(state.uri.queryParameters['type']!),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/batch/:id',
        builder: (_, state) => BatchDetailScreen(batchId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/daily',
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return DailyEntryScreen(
            batchId: q['batch'],
            date: q['date'] == null ? null : DateTime.tryParse(q['date']!),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/expense/new',
        builder: (_, state) => AddExpenseScreen(
          batchId: state.uri.queryParameters['batch'],
          category: state.uri.queryParameters['category'] == null
              ? null
              : ExpenseCategory.fromCode(state.uri.queryParameters['category']!),
        ),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/income/new',
        builder: (_, state) {
          final q = state.uri.queryParameters;
          return AddIncomeScreen(
            batchId: q['batch'],
            category: q['category'] == null ? null : IncomeCategory.fromCode(q['category']!),
          );
        },
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.notifications,
        builder: (_, __) => const NotificationsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.editFarm,
        builder: (_, __) => const FarmInfoEditScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.editBirds,
        builder: (_, __) => const BirdTypesEditScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.editBusiness,
        builder: (_, __) => const BusinessEditScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.reports,
        builder: (_, __) => const ReportsScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.eggStock,
        builder: (_, __) => const EggStockScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.feedStock,
        builder: (_, __) => const FeedStockScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.hatchery,
        builder: (_, __) => const HatchListScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: Routes.newHatch,
        builder: (_, __) => const NewHatchScreen(),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/hatch/:id',
        builder: (_, state) => HatchDetailScreen(hatchId: state.pathParameters['id']!),
      ),
      GoRoute(
        parentNavigatorKey: _rootKey,
        path: '/vaccines',
        builder: (_, state) => VaccinesScreen(
          batchId: state.uri.queryParameters['batch'],
          medication: state.uri.queryParameters['tab'] == 'med',
        ),
      ),
    ],
  );
}
