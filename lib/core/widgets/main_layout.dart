import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:app_arzsuite/core/widgets/app_side_menu.dart';
import 'package:app_arzsuite/core/widgets/cl_backdrop.dart';
import 'package:app_arzsuite/features/home/views/home_view.dart';
import 'package:app_arzsuite/features/activities/views/activities_dashboard_view.dart';
import 'package:app_arzsuite/features/profile/views/health_view.dart';
import 'package:app_arzsuite/features/profile/views/profile_view.dart';
import 'package:app_arzsuite/features/auth/views/login_view.dart';
import 'package:app_arzsuite/core/providers/auth_provider.dart';
import 'package:app_arzsuite/core/providers/api_client_notifier.dart';

/// Layout principal de la app con el fondo degradado `ClBackdrop` (`sys.backdrop`)
/// y la barra de navegación flotante de 4 destinos:
/// `0: Inicio`, `1: Actividades`, `2: Salud`, `3: Perfil`.
class MainLayout extends ConsumerStatefulWidget {
  final Widget child;
  final int activeIndex;
  final bool useSafeAreaTop;

  const MainLayout({
    super.key,
    required this.child,
    this.activeIndex = 0,
    this.useSafeAreaTop = true,
  });

  @override
  ConsumerState<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends ConsumerState<MainLayout> {
  void _onItemSelected(int index) {
    if (widget.activeIndex == index) return;

    PageRouteBuilder? route;
    if (index == 0) {
      route = PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const HomeView(),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      );
    } else if (index == 1) {
      route = PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const ActivitiesDashboardView(),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      );
    } else if (index == 2) {
      route = PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const MainLayout(
          activeIndex: 2,
          useSafeAreaTop: false,
          child: HealthView(),
        ),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      );
    } else if (index == 3) {
      route = PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => const ProfileView(),
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
      );
    }

    if (route != null) {
      Navigator.of(context).pushAndRemoveUntil(route, (route) => false);
    }
  }

  void _onLogout() {
    ref.read(authProvider.notifier).lockSession();
    ref.read(apiClientNotifierProvider.notifier).updateToken('');
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginView()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(authProvider, (previous, current) {
      if (current == null) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginView()),
          (route) => false,
        );
      }
    });

    final bool isDesktop = MediaQuery.of(context).size.width >= AppTheme.breakpointDesktop;

    return Stack(
      children: [
        const Positioned.fill(
          child: ClBackdrop(),
        ),
        Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          bottomNavigationBar: !isDesktop
              ? SafeArea(
                  top: false,
                  child: AppIslandMenu(
                    selectedIndex: widget.activeIndex,
                    onItemSelected: _onItemSelected,
                    onLogout: _onLogout,
                    isDesktop: false,
                  ),
                )
              : null,
          body: SafeArea(
            top: widget.useSafeAreaTop,
            bottom: false,
            child: Row(
              children: [
                if (isDesktop)
                  AppIslandMenu(
                    selectedIndex: widget.activeIndex,
                    onItemSelected: _onItemSelected,
                    onLogout: _onLogout,
                    isDesktop: true,
                  ),
                Expanded(
                  child: widget.child,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
