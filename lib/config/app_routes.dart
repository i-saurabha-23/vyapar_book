import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/view/auth/login_screen.dart';
import 'package:vyapar_book/view/auth/register_screen.dart';
import 'package:vyapar_book/view/party/party.dart';
import 'package:vyapar_book/view/profile/profile_screen.dart';
import 'package:vyapar_book/view/quotation/quotation.dart';
import 'package:vyapar_book/view/splash/splash_screen.dart';
import 'package:vyapar_book/view_model/auth_view_model.dart';
import 'package:vyapar_book/widgets/widgets.dart';

abstract final class AppRoutePaths {
  static const String splash = '/';
  static const String login = '/login';
  static const String register = '/register';
  static const String dashboard = '/dashboard';
  static const String customers = '/customers';
  static const String customerCreate = '/customers/new';
  static const String customerView = '/customers/:partyId';
  static const String customerEdit = '/customers/:partyId/edit';
  static const String vendors = '/vendors';
  static const String vendorCreate = '/vendors/new';
  static const String vendorView = '/vendors/:partyId';
  static const String vendorEdit = '/vendors/:partyId/edit';
  static const String quotations = '/quotations';
  static const String quotationCreate = '/quotations/new';
  static const String quotationView = '/quotations/:quotationId';
  static const String quotationEdit = '/quotations/:quotationId/edit';
  static const String quotationReceivedView = '/quotations/received/:quotationId';
  static const String purchaseOrders = '/purchase-orders';
  static const String invoices = '/invoices';
  static const String profile = '/profile';
  static const String about = '/about';
  static const String settings = '/settings';

  static String customerViewPath(String partyId) => '/customers/$partyId';
  static String customerEditPath(String partyId) => '/customers/$partyId/edit';
  static String vendorViewPath(String partyId) => '/vendors/$partyId';
  static String vendorEditPath(String partyId) => '/vendors/$partyId/edit';
  static String quotationViewPath(String quotationId) => '/quotations/$quotationId';
  static String quotationEditPath(String quotationId) =>
      '/quotations/$quotationId/edit';
  static String quotationReceivedViewPath(String quotationId) =>
      '/quotations/received/$quotationId';
}

class AppMenuItem {
  const AppMenuItem({
    required this.title,
    required this.path,
    required this.icon,
  });

  final String title;
  final String path;
  final IconData icon;
}

abstract final class AppRoutes {
  static final GlobalKey<NavigatorState> rootNavigatorKey =
      GlobalKey<NavigatorState>();

  static const List<AppMenuItem> menus = [
    AppMenuItem(
      title: 'Dashboard',
      path: AppRoutePaths.dashboard,
      icon: Icons.dashboard_outlined,
    ),
    AppMenuItem(
      title: 'Customers',
      path: AppRoutePaths.customers,
      icon: Icons.people_alt_outlined,
    ),
    AppMenuItem(
      title: 'Vendors',
      path: AppRoutePaths.vendors,
      icon: Icons.storefront_outlined,
    ),
    AppMenuItem(
      title: 'Quotations',
      path: AppRoutePaths.quotations,
      icon: Icons.request_quote_outlined,
    ),
    AppMenuItem(
      title: 'Purchase Orders',
      path: AppRoutePaths.purchaseOrders,
      icon: Icons.shopping_cart_outlined,
    ),
    AppMenuItem(
      title: 'Invoices',
      path: AppRoutePaths.invoices,
      icon: Icons.receipt_long_outlined,
    ),
    AppMenuItem(
      title: 'Profile',
      path: AppRoutePaths.profile,
      icon: Icons.person_outline,
    ),
    AppMenuItem(
      title: 'About',
      path: AppRoutePaths.about,
      icon: Icons.info_outline,
    ),
    AppMenuItem(
      title: 'Settings',
      path: AppRoutePaths.settings,
      icon: Icons.settings_outlined,
    ),
  ];

  static final GoRouter router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: AppRoutePaths.splash,
    routes: [
      GoRoute(
        path: AppRoutePaths.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: AppRoutePaths.login,
        name: 'login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: AppRoutePaths.register,
        name: 'register',
        builder: (context, state) => const RegisterScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return AppShellScaffold(
            currentPath: state.uri.path,
            destinations: menus
                .map(
                  (menu) => AppShellDestination(
                    title: menu.title,
                    path: menu.path,
                    icon: menu.icon,
                  ),
                )
                .toList(growable: false),
            onSelectPath: (path) {
              if (state.uri.path != path) {
                context.go(path);
              }
            },
            onLogout: () async {
              final authViewModel = context.read<AuthViewModel>();
              final shouldLogout = await showAppConfirmDialog(
                context: context,
                title: 'Logout',
                message: 'Do you want to logout from Vyapar Book?',
                confirmText: 'Logout',
                isDestructive: true,
              );
              if (!shouldLogout) return;
              await authViewModel.logout();
              if (context.mounted) {
                context.go(AppRoutePaths.login);
              }
            },
            child: child,
          );
        },
        routes:
            menus
                .map(
                  (menu) => GoRoute(
                    path: menu.path,
                    name: menu.title.toLowerCase().replaceAll(' ', '_'),
                    pageBuilder: (context, state) => NoTransitionPage<void>(
                      key: state.pageKey,
                      child: menu.path == AppRoutePaths.profile
                          ? const ProfileScreen()
                          : menu.path == AppRoutePaths.customers
                          ? const PartyListScreen(type: PartyType.customer)
                          : menu.path == AppRoutePaths.vendors
                          ? const PartyListScreen(type: PartyType.vendor)
                          : menu.path == AppRoutePaths.quotations
                          ? const QuotationListScreen()
                          : _MenuScreen(title: menu.title),
                    ),
                  ),
                )
                .toList()
              ..addAll([
                GoRoute(
                  path: AppRoutePaths.quotationCreate,
                  name: 'quotation_create',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: const QuotationFormScreen(),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.quotationReceivedView,
                  name: 'quotation_received_view',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: QuotationReceivedViewScreen(
                      quotationId: state.pathParameters['quotationId'] ?? '',
                    ),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.quotationEdit,
                  name: 'quotation_edit',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: QuotationFormScreen(
                      quotationId: state.pathParameters['quotationId'],
                    ),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.quotationView,
                  name: 'quotation_view',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: QuotationViewScreen(
                      quotationId: state.pathParameters['quotationId'] ?? '',
                    ),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.customerCreate,
                  name: 'customer_create',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: const PartyFormScreen(type: PartyType.customer),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.customerView,
                  name: 'customer_view',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: PartyViewScreen(
                      type: PartyType.customer,
                      partyId: state.pathParameters['partyId'] ?? '',
                    ),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.customerEdit,
                  name: 'customer_edit',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: PartyFormScreen(
                      type: PartyType.customer,
                      partyId: state.pathParameters['partyId'] ?? '',
                    ),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.vendorCreate,
                  name: 'vendor_create',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: const PartyFormScreen(type: PartyType.vendor),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.vendorView,
                  name: 'vendor_view',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: PartyViewScreen(
                      type: PartyType.vendor,
                      partyId: state.pathParameters['partyId'] ?? '',
                    ),
                  ),
                ),
                GoRoute(
                  path: AppRoutePaths.vendorEdit,
                  name: 'vendor_edit',
                  pageBuilder: (context, state) => NoTransitionPage<void>(
                    key: state.pageKey,
                    child: PartyFormScreen(
                      type: PartyType.vendor,
                      partyId: state.pathParameters['partyId'] ?? '',
                    ),
                  ),
                ),
              ]),
      ),
    ],
  );
}

class _MenuScreen extends StatelessWidget {
  const _MenuScreen({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: AppInsets.screen,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.headlineSmall),
              AppGaps.vSm,
              Text(
                'Reusable card, list and table widgets are active for consistency.',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              AppGaps.vMd,
              Row(
                children: [
                  Expanded(
                    child: AppCancelButton(label: 'Cancel', onPressed: () {}),
                  ),
                  AppGaps.hSm,
                  Expanded(
                    child: AppDeleteButton(label: 'Delete', onPressed: () {}),
                  ),
                ],
              ),
            ],
          ),
        ),
        AppGaps.vMd,
        AppCard(
          child: Column(
            children: const [
              AppListItem(
                title: 'Quick Action 1',
                subtitle: 'Standardized list item component',
                leading: Icon(Icons.bolt_outlined),
              ),
              Divider(height: 1),
              AppListItem(
                title: 'Quick Action 2',
                subtitle: 'Same spacing and style across modules',
                leading: Icon(Icons.checklist_outlined),
              ),
            ],
          ),
        ),
        AppGaps.vMd,
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Text('Header Row Table'),
              SizedBox(height: 8),
              AppDataTable(
                type: AppTableType.headerRow,
                headers: ['Item', 'Status'],
                rows: [
                  [DataCell(Text('Sample 1')), DataCell(Text('Ready'))],
                  [DataCell(Text('Sample 2')), DataCell(Text('Pending'))],
                ],
              ),
              SizedBox(height: 16),
              Text('Header Column Table'),
              SizedBox(height: 8),
              AppDataTable(
                type: AppTableType.headerColumn,
                rows: [
                  [DataCell(Text('Customers')), DataCell(Text('124'))],
                  [DataCell(Text('Vendors')), DataCell(Text('38'))],
                ],
              ),
              SizedBox(height: 16),
              Text('Header Row + Column Table'),
              SizedBox(height: 8),
              AppDataTable(
                type: AppTableType.headerRowAndColumn,
                headers: ['Type', 'Amount', 'Status'],
                rows: [
                  [
                    DataCell(Text('Invoice')),
                    DataCell(Text('INR 12,500')),
                    DataCell(Text('Paid')),
                  ],
                  [
                    DataCell(Text('Purchase')),
                    DataCell(Text('INR 8,200')),
                    DataCell(Text('Due')),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
