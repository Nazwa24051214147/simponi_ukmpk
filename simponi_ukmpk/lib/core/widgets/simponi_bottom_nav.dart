import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/routes.dart';
import '../../features/auth/providers/auth_provider.dart';
import '../theme/app_theme.dart';

class SimponiBottomNav extends StatelessWidget {
  final int currentIndex;

  const SimponiBottomNav({
    super.key,
    required this.currentIndex,
  });

  static const List<_NavItem> _items = [
    _NavItem(
      label: 'Beranda',
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
    ),
    _NavItem(
      label: 'Jadwal',
      icon: Icons.schedule_outlined,
      activeIcon: Icons.schedule_rounded,
    ),
    _NavItem(
      label: 'Proker',
      icon: Icons.event_note_outlined,
      activeIcon: Icons.event_note_rounded,
    ),
    _NavItem(
      label: 'Profil',
      icon: Icons.person_outline_rounded,
      activeIcon: Icons.person_rounded,
    ),
  ];

  void _onTap(BuildContext context, int index) {
    if (index == currentIndex) return;

    final navigator = Navigator.of(context);
    if (index == 0) {
      final role = context.read<AuthProvider>().user?.primaryRole ?? 'anggota';
      final dashboardRoute = AppRoutes.dashboardForRole(role);
      navigator.pushNamedAndRemoveUntil(dashboardRoute, (route) => false);
      return;
    }

    final targetRoute = switch (index) {
      1 => AppRoutes.jadwal,
      2 => AppRoutes.programKerja,
      3 => AppRoutes.profil,
      _ => AppRoutes.profil,
    };

    if (currentIndex == 0) {
      navigator.pushNamed(targetRoute);
    } else {
      navigator.pushReplacementNamed(targetRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isCompact = screenWidth < 360;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          isCompact ? 12 : 16,
          6,
          isCompact ? 12 : 16,
          10,
        ),
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppTheme.deepNavy.withValues(alpha: 0.08),
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.deepNavy.withValues(alpha: 0.12),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Row(
                children: List.generate(_items.length, (index) {
                  final item = _items[index];
                  final isActive = index == currentIndex;

                  return Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => _onTap(context, index),
                        borderRadius: BorderRadius.circular(22),
                        splashColor: AppTheme.teal.withValues(alpha: 0.10),
                        highlightColor: AppTheme.teal.withValues(alpha: 0.06),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOut,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isActive
                                ? AppTheme.teal.withValues(alpha: 0.11)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isActive ? item.activeIcon : item.icon,
                                size: isCompact ? 21 : 23,
                                color: isActive
                                    ? AppTheme.teal
                                    : AppTheme.deepNavy.withValues(alpha: 0.62),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                item.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: isCompact ? 10.5 : 11.5,
                                  fontWeight: isActive
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: isActive
                                      ? AppTheme.teal
                                      : AppTheme.deepNavy.withValues(alpha: 0.72),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
  });
}
