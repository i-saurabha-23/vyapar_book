import 'package:flutter/material.dart';
import 'package:vyapar_book/config/app_sizes.dart';
import 'package:vyapar_book/config/themes.dart';

class AppShellDestination {
  const AppShellDestination({
    required this.title,
    required this.path,
    required this.icon,
  });

  final String title;
  final String path;
  final IconData icon;
}

class AppShellScaffold extends StatelessWidget {
  const AppShellScaffold({
    required this.destinations,
    required this.currentPath,
    required this.onSelectPath,
    required this.onLogout,
    required this.child,
    super.key,
  });

  final List<AppShellDestination> destinations;
  final String currentPath;
  final ValueChanged<String> onSelectPath;
  final VoidCallback onLogout;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 900;
    final currentTitle = _titleForPath();

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            SizedBox(
              width: 260,
              child: _DesktopSidebar(
                currentPath: currentPath,
                destinations: destinations,
                onSelectPath: onSelectPath,
                onLogout: onLogout,
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(currentTitle)),
      body: child,
      bottomNavigationBar: _MobileBottomNav(
        currentPath: currentPath,
        destinations: destinations,
        onSelectPath: onSelectPath,
        onLogout: onLogout,
      ),
    );
  }

  String _titleForPath() {
    for (final destination in destinations) {
      if (destination.path == currentPath) {
        return destination.title;
      }
    }
    return 'Vyapar Book';
  }
}

class _DesktopSidebar extends StatelessWidget {
  const _DesktopSidebar({
    required this.currentPath,
    required this.destinations,
    required this.onSelectPath,
    required this.onLogout,
  });

  final String currentPath;
  final List<AppShellDestination> destinations;
  final ValueChanged<String> onSelectPath;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: SafeArea(
        child: Padding(
          padding: AppInsets.allLg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Vyapar Book',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              AppGaps.vLg,
              const Divider(),
              AppGaps.vSm,
              Expanded(
                child: ListView.separated(
                  itemCount: destinations.length,
                  separatorBuilder: (_, _) => AppGaps.vXs,
                  itemBuilder: (context, index) {
                    final destination = destinations[index];
                    return _NavTile(
                      icon: destination.icon,
                      label: destination.title,
                      selected: currentPath == destination.path,
                      onTap: () => onSelectPath(destination.path),
                    );
                  },
                ),
              ),
              const Divider(),
              AppGaps.vSm,
              _NavTile(
                icon: Icons.logout_rounded,
                label: 'Logout',
                selected: false,
                destructive: true,
                onTap: onLogout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MobileBottomNav extends StatelessWidget {
  const _MobileBottomNav({
    required this.currentPath,
    required this.destinations,
    required this.onSelectPath,
    required this.onLogout,
  });

  final String currentPath;
  final List<AppShellDestination> destinations;
  final ValueChanged<String> onSelectPath;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 74,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: AppInsets.hMd,
            children: [
              ...destinations.map(
                (destination) => Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSizes.xs),
                  child: _MobileNavItem(
                    icon: destination.icon,
                    label: destination.title,
                    selected: currentPath == destination.path,
                    onTap: () => onSelectPath(destination.path),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSizes.xs),
                child: _MobileNavItem(
                  icon: Icons.logout_rounded,
                  label: 'Logout',
                  selected: false,
                  destructive: true,
                  onTap: onLogout,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selectedColor = destructive ? AppColors.error : AppColors.primary;
    final textColor = selected
        ? selectedColor
        : (destructive ? AppColors.error : AppColors.textSecondary);
    final bgColor = selected ? selectedColor.withValues(alpha: 0.12) : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.radiusMd),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppSizes.radiusMd),
          ),
          child: Padding(
            padding: AppInsets.hMd.add(AppInsets.vMd),
            child: Row(
              children: [
                Icon(icon, size: AppSizes.iconMd, color: textColor),
                AppGaps.hSm,
                Text(
                  label,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: textColor,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MobileNavItem extends StatelessWidget {
  const _MobileNavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final bool destructive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final selectedColor = destructive ? AppColors.error : AppColors.primary;
    final fgColor = selected
        ? selectedColor
        : (destructive ? AppColors.error : AppColors.textSecondary);
    final bgColor = selected ? selectedColor.withValues(alpha: 0.12) : null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppSizes.radiusPill),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppSizes.radiusPill),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.md,
              vertical: AppSizes.sm,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: AppSizes.iconMd, color: fgColor),
                AppGaps.vXs,
                Text(
                  label,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: fgColor,
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
