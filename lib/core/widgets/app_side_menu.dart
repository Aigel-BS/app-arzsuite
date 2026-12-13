import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';

/// Barra de navegación del Sistema de Diseño Centro Libanés (`comp.navigationBar` · Sección 3.4).
///
/// - Cuatro destinos: `Inicio` (0), `Actividades` (1), `Salud` (2) y `Perfil` (3).
/// - Flota sobre el contenido (`height: 68`, `radius: 28`, `marginX: 16`, `marginBottom: 16`).
/// - Oscura en los dos modos (`navContainer`: `#1D1B16` en claro, `#0D1512` en oscuro).
/// - Destino activo: ícono relleno en `navActive` (`#E0C563`) sobre píldora de `52 × 32` al 18%,
///   y etiqueta en blanco.
/// - Destinos inactivos: ícono en contorno y etiqueta visible en `navOnContainer`.
class AppIslandMenu extends ConsumerStatefulWidget {
  final int selectedIndex;
  final Function(int) onItemSelected;
  final VoidCallback? onLogout;
  final bool isDesktop;

  const AppIslandMenu({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.isDesktop,
    this.onLogout,
  });

  @override
  ConsumerState<AppIslandMenu> createState() => _AppIslandMenuState();
}

class _AppIslandMenuState extends ConsumerState<AppIslandMenu> {
  static const List<_NavDestinationSpec> _destinations = [
    _NavDestinationSpec(
      label: 'Inicio',
      iconOutlined: Icons.home_outlined,
      iconFilled: Icons.home_rounded,
    ),
    _NavDestinationSpec(
      label: 'Actividades',
      iconOutlined: Icons.calendar_today_outlined,
      iconFilled: Icons.calendar_today_rounded,
    ),
    _NavDestinationSpec(
      label: 'Salud',
      iconOutlined: Icons.monitor_heart_outlined,
      iconFilled: Icons.monitor_heart_rounded,
    ),
    _NavDestinationSpec(
      label: 'Perfil',
      iconOutlined: Icons.person_outline_rounded,
      iconFilled: Icons.person_rounded,
    ),
  ];

  void _handleTap(int index) {
    if (index == widget.selectedIndex) return;
    widget.onItemSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    return widget.isDesktop
        ? _buildDesktopNavRail(context)
        : _buildMobileNavigationBar(context);
  }

  Widget _buildMobileNavigationBar(BuildContext context) {
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: ClTokens.navBarHeight,
      margin: const EdgeInsets.fromLTRB(
        ClTokens.navBarMargin,
        0,
        ClTokens.navBarMargin,
        ClTokens.navBarMargin,
      ),
      decoration: BoxDecoration(
        color: cl.navContainer,
        borderRadius: BorderRadius.circular(ClTokens.radiusExtraLarge),
        boxShadow: ClTokens.elevationLevel3(isDark),
        border: isDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.07), width: 1)
            : null,
      ),
      child: Row(
        children: List.generate(_destinations.length, (i) {
          final dest = _destinations[i];
          final isSelected = widget.selectedIndex == i;
          return Expanded(
            child: Semantics(
              button: true,
              selected: isSelected,
              label: dest.label,
              child: GestureDetector(
                onTap: () => _handleTap(i),
                behavior: HitTestBehavior.opaque,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOutCubic,
                      width: ClTokens.navIndicatorWidth,
                      height: ClTokens.navIndicatorHeight,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? cl.navActive.withValues(alpha: 0.18)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(ClTokens.radiusFull),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        isSelected ? dest.iconFilled : dest.iconOutlined,
                        size: 24,
                        color: isSelected ? cl.navActive : cl.navOnContainer,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      dest.label,
                      style: tt.labelSmall?.copyWith(
                        color: isSelected ? Colors.white : cl.navOnContainer,
                        fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildDesktopNavRail(BuildContext context) {
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      width: 88,
      margin: const EdgeInsets.all(ClTokens.space6),
      decoration: BoxDecoration(
        color: cl.navContainer,
        borderRadius: BorderRadius.circular(ClTokens.radiusExtraLarge),
        boxShadow: ClTokens.elevationLevel3(isDark),
        border: isDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.07), width: 1)
            : null,
      ),
      child: Column(
        children: [
          const SizedBox(height: ClTokens.space6),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
              border: Border.all(color: const Color(0x8C968120), width: 1.5),
            ),
            child: Image.asset(
              'assets/images/logo-centro-libanes.png',
              height: 28,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: ClTokens.space7),
          Expanded(
            child: Column(
              children: List.generate(_destinations.length, (i) {
                final dest = _destinations[i];
                final isSelected = widget.selectedIndex == i;
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: GestureDetector(
                    onTap: () => _handleTap(i),
                    behavior: HitTestBehavior.opaque,
                    child: Column(
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: ClTokens.navIndicatorWidth,
                          height: ClTokens.navIndicatorHeight,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? cl.navActive.withValues(alpha: 0.18)
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(ClTokens.radiusFull),
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            isSelected ? dest.iconFilled : dest.iconOutlined,
                            size: 24,
                            color: isSelected ? cl.navActive : cl.navOnContainer,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dest.label,
                          style: tt.labelSmall?.copyWith(
                            color: isSelected ? Colors.white : cl.navOnContainer,
                            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavDestinationSpec {
  final String label;
  final IconData iconOutlined;
  final IconData iconFilled;

  const _NavDestinationSpec({
    required this.label,
    required this.iconOutlined,
    required this.iconFilled,
  });
}
