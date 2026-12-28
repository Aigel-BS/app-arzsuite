import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

// =============================================================================
// 3.3 BARRA SUPERIOR (Principal y de Detalle) + Placa del Logotipo (2.7.4)
// =============================================================================

/// Placa blanca del logotipo oficial (`comp.logoBox`).
/// En modo oscuro la placa sigue siendo blanca porque los colores del logotipo
/// no cambian con el modo (Manual de Identidad 2018 · Sección 2.7.4).
class ClLogoBox extends StatelessWidget {
  const ClLogoBox({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Semantics(
      label: 'Centro Libanés',
      image: true,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
          border: Border.all(
            color: const Color(0x8C968120), // rgba(150, 129, 32, 0.55)
            width: 2,
          ),
          boxShadow: ClTokens.elevationLevel2(isDark),
        ),
        child: Image.asset(
          'assets/images/logo-centro-libanes.png',
          height: 36,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) => const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.park_rounded, color: Color(0xFF968120), size: 22),
              SizedBox(width: 6),
              Text(
                'Centro Libanés',
                style: TextStyle(
                  color: Color(0xFF100F0D),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Botón de ícono circular de 44 px visibles y área de toque de 48 × 48 px (`comp.iconButton`).
class ClIconButton extends StatelessWidget {
  final IconData icon;
  final String semanticLabel;
  final VoidCallback onPressed;
  final bool showBadgeDot;
  final Color? backgroundColor;
  final Color? iconColor;

  const ClIconButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
    this.showBadgeDot = false,
    this.backgroundColor,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    final bg = backgroundColor ?? (isDark ? cs.surfaceContainerHigh : Colors.white);
    final fg = iconColor ?? cs.onSurface;

    return Semantics(
      button: true,
      label: semanticLabel,
      child: SizedBox(
        width: ClTokens.iconButtonTouchTarget,
        height: ClTokens.iconButtonTouchTarget,
        child: Center(
          child: Container(
            width: ClTokens.iconButtonSize,
            height: ClTokens.iconButtonSize,
            decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              boxShadow: ClTokens.elevationLevel2(isDark),
              border: isDark
                  ? Border.all(color: Colors.white.withValues(alpha: 0.14), width: 1)
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onPressed,
                customBorder: const CircleBorder(),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Icon(icon, size: 22, color: fg),
                    if (showBadgeDot)
                      Positioned(
                        top: 10,
                        right: 10,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: cs.error,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Barra superior principal (`comp.topAppBar.heightMain` = 64 px).
/// Lleva la placa del logotipo a la izquierda y los botones de ícono a la derecha ("Mi carnet", "Avisos").
/// No lleva título.
class ClMainTopBar extends StatelessWidget {
  final VoidCallback? onCarnetTap;
  final VoidCallback? onAvisosTap;
  final bool hasUnreadAvisos;
  final List<Widget>? extraActions;

  const ClMainTopBar({
    super.key,
    this.onCarnetTap,
    this.onAvisosTap,
    this.hasUnreadAvisos = false,
    this.extraActions,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: ClTokens.topAppBarMainHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const ClLogoBox(),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (extraActions != null) ...extraActions!,
                if (onCarnetTap != null)
                  ClIconButton(
                    icon: Icons.qr_code_2_rounded,
                    semanticLabel: 'Mi carnet',
                    onPressed: onCarnetTap!,
                  ),
                if (onAvisosTap != null) ...[
                  const SizedBox(width: ClTokens.space2),
                  ClIconButton(
                    icon: Icons.notifications_none_rounded,
                    semanticLabel: 'Avisos',
                    showBadgeDot: hasUnreadAvisos,
                    onPressed: onAvisosTap!,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Barra superior de detalle (`comp.topAppBar.height` = 56 px).
/// Flecha para regresar a la izquierda y nombre de la pantalla en `titleMedium`.
class ClDetailTopBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final VoidCallback? onBack;
  final List<Widget>? actions;
  final bool overPhoto;

  const ClDetailTopBar({
    super.key,
    required this.title,
    this.onBack,
    this.actions,
    this.overPhoto = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(ClTokens.topAppBarHeight);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    if (overPhoto) {
      return SafeArea(
        bottom: false,
        child: SizedBox(
          height: ClTokens.topAppBarHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ClTokens.space4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                ClIconButton(
                  icon: Icons.arrow_back_rounded,
                  semanticLabel: 'Regresar',
                  onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                ),
                if (actions != null)
                  Row(mainAxisSize: MainAxisSize.min, children: actions!),
              ],
            ),
          ),
        ),
      );
    }

    return SafeArea(
      bottom: false,
      child: SizedBox(
        height: ClTokens.topAppBarHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.space3),
          child: Row(
            children: [
              Semantics(
                button: true,
                label: 'Regresar',
                child: SizedBox(
                  width: ClTokens.minTouchTarget,
                  height: ClTokens.minTouchTarget,
                  child: IconButton(
                    icon: Icon(Icons.arrow_back_rounded, color: cs.onSurface),
                    tooltip: 'Regresar',
                    onPressed: onBack ?? () => Navigator.of(context).maybePop(),
                  ),
                ),
              ),
              const SizedBox(width: ClTokens.space2),
              Expanded(
                child: Text(
                  title,
                  style: tt.titleMedium?.copyWith(color: cs.onSurface),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (actions != null) ...actions!,
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 3.7 INDICADOR DE ESTADO (`comp.statusBadge`)
// =============================================================================

enum ClBadgeVariant {
  success, // "Inscrita", "En rango", "Membresía activa", "Estás al corriente"
  warning, // "Quedan 2 lugares"
  error,   // "Sin lugares", "Fuera de rango"
  info,    // "Nuevo horario"
  neutral, // "Sin costo", "Lun a jue · sesión 2 de 4"
  brand,   // "Socios titulares", "Nuevo"
}

/// Indicador de estado de 24 px de alto, radio 8, relleno horizontal 8 (`comp.statusBadge`).
/// Siempre lleva texto (y opcionalmente ícono) además del color (WCAG 1.4.1).
class ClStatusBadge extends StatelessWidget {
  final String label;
  final ClBadgeVariant variant;
  final IconData? icon;

  const ClStatusBadge({
    super.key,
    required this.label,
    this.variant = ClBadgeVariant.neutral,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    late Color bg;
    late Color fg;
    IconData? resolvedIcon = icon;

    switch (variant) {
      case ClBadgeVariant.success:
        bg = cl.successContainer;
        fg = cl.onSuccessContainer;
        resolvedIcon ??= Icons.check_circle_rounded;
        break;
      case ClBadgeVariant.warning:
        bg = cl.warningContainer;
        fg = cl.onWarningContainer;
        resolvedIcon ??= Icons.schedule_rounded;
        break;
      case ClBadgeVariant.error:
        bg = cs.errorContainer;
        fg = cs.onErrorContainer;
        resolvedIcon ??= Icons.block_rounded;
        break;
      case ClBadgeVariant.info:
        bg = cl.infoContainer;
        fg = cl.onInfoContainer;
        break;
      case ClBadgeVariant.brand:
        bg = cs.primaryContainer;
        fg = cs.onPrimaryContainer;
        break;
      case ClBadgeVariant.neutral:
        bg = cs.surfaceContainerHigh;
        fg = cs.onSurfaceVariant;
        break;
    }

    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(ClTokens.radiusSmall),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (resolvedIcon != null) ...[
            Icon(resolvedIcon, size: 14, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: tt.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
              height: 1.1,
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3.6 TARJETA (`comp.card`) Y MOSAICO CON FOTO (`comp.photoTile`)
// =============================================================================

/// Tarjeta del Sistema de Diseño (`comp.card`: radio 20, relleno 16, elevación nivel 1).
class ClCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;

  const ClCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(ClTokens.space5),
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: backgroundColor ?? cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
        boxShadow: ClTokens.elevationLevel1(isDark),
        border: isDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.07), width: 1)
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
          child: Padding(
            padding: padding,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Mosaico con foto (`comp.photoTile`: alto 152 o variable, radio 20, relleno 12, velo oscuro).
class ClPhotoTile extends StatelessWidget {
  final String title;
  final String? subtitle;
  final String? categoryPill;
  final Widget? bottomBadge;
  final ImageProvider? image;
  final VoidCallback? onTap;
  final VoidCallback? onFavoriteTap;
  final bool isFavorite;
  final double height;

  const ClPhotoTile({
    super.key,
    required this.title,
    this.subtitle,
    this.categoryPill,
    this.bottomBadge,
    this.image,
    this.onTap,
    this.onFavoriteTap,
    this.isFavorite = false,
    this.height = 152,
  });

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
        boxShadow: ClTokens.elevationLevel1(isDark),
        border: isDark
            ? Border.all(color: Colors.white.withValues(alpha: 0.07), width: 1)
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          _buildFallbackBg(),
          if (image != null)
            Image(
              image: image!,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
              frameBuilder: (ctx, child, frame, wasSynchronouslyLoaded) {
                if (wasSynchronouslyLoaded) return child;
                return AnimatedOpacity(
                  opacity: frame == null ? 0.0 : 1.0,
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOut,
                  child: child,
                );
              },
              errorBuilder: (_, __, ___) => const SizedBox.shrink(),
            ),
          // Velo oscuro para garantizar contraste 4.5:1 del texto blanco
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x33000000),
                  Color(0x73000000),
                  Color(0xE60D1512),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(ClTokens.space4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (categoryPill != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(ClTokens.radiusFull),
                            ),
                            child: Text(
                              categoryPill!,
                              style: tt.labelSmall?.copyWith(color: Colors.white),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        if (onFavoriteTap != null)
                          Semantics(
                            button: true,
                            label: isFavorite
                                ? 'Quitar de favoritos'
                                : 'Guardar en favoritos',
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onFavoriteTap,
                              child: Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.42),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.white.withValues(alpha: 0.24),
                                    width: 1,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Icon(
                                  isFavorite
                                      ? Icons.favorite_rounded
                                      : Icons.favorite_border_rounded,
                                  color: isFavorite
                                      ? const Color(0xFFFF6B81)
                                      : Colors.white,
                                  size: 17,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: tt.titleSmall?.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (subtitle != null) ...[
                          const SizedBox(height: 2),
                          Text(
                            subtitle!,
                            style: tt.bodySmall?.copyWith(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        if (bottomBadge != null) ...[
                          const SizedBox(height: 8),
                          bottomBadge!,
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackBg() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF2B483D),
            Color(0xFF193128),
            Color(0xFF3E3400),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// 3.9 ELEMENTO DE LISTA (`comp.listItem`)
// =============================================================================

/// Elemento de lista de al menos 64 de alto, relleno horizontal 16, gap 12,
/// y caja de ícono de 40 × 40 en `accentContainer` con radio 12 (`comp.listItem`).
class ClListItem extends StatelessWidget {
  final IconData? icon;
  final String? overline;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final String? actionLabel;
  final VoidCallback? onTap;
  final bool showChevron;
  final bool isDestructive;
  final Color? backgroundColor;

  const ClListItem({
    super.key,
    this.icon,
    this.overline,
    required this.title,
    this.subtitle,
    this.trailing,
    this.actionLabel,
    this.onTap,
    this.showChevron = false,
    this.isDestructive = false,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    final fgColor = isDestructive ? cs.error : cs.onSurface;

    return Material(
      color: backgroundColor ?? Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: ClTokens.listItemMinHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ClTokens.space5,
              vertical: ClTokens.space4,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Container(
                    width: ClTokens.listItemIconBox,
                    height: ClTokens.listItemIconBox,
                    decoration: BoxDecoration(
                      color: isDestructive ? cs.errorContainer : cl.accentContainer,
                      borderRadius: BorderRadius.circular(ClTokens.radiusMedium),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isDestructive ? cs.error : cl.accent,
                    ),
                  ),
                  const SizedBox(width: ClTokens.space4),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (overline != null && overline!.isNotEmpty) ...[
                        Text(
                          overline!,
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        title,
                        style: tt.titleSmall?.copyWith(color: fgColor),
                      ),
                      if (subtitle != null && subtitle!.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
                if (actionLabel != null) ...[
                  const SizedBox(width: ClTokens.space3),
                  Text(
                    actionLabel!,
                    style: tt.labelMedium?.copyWith(color: cl.accent),
                  ),
                ],
                if (trailing != null) ...[
                  const SizedBox(width: ClTokens.space3),
                  trailing!,
                ],
                if (showChevron) ...[
                  const SizedBox(width: ClTokens.space2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// 3.10 AVISO (`comp.banner`)
// =============================================================================

enum ClBannerVariant {
  info,      // Azul: "Tu información de salud es privada"
  success,   // Verde: "Quedaste inscrita"
  warning,   // Ámbar: "Sin conexión"
  error,     // Rojo: "No pudimos guardar tu inscripción"
  practical, // Dorado (accentContainer): "Qué llevar: Ropa cómoda..."
}

/// Aviso dentro de la pantalla (`comp.banner`: radio 16, relleno 16, gap 12).
class ClBanner extends StatelessWidget {
  final String title;
  final String? message;
  final ClBannerVariant variant;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  const ClBanner({
    super.key,
    required this.title,
    this.message,
    this.variant = ClBannerVariant.info,
    this.icon,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;
    final tt = Theme.of(context).textTheme;

    late Color bg;
    late Color fg;
    late IconData resolvedIcon;

    switch (variant) {
      case ClBannerVariant.info:
        bg = cl.infoContainer;
        fg = cl.onInfoContainer;
        resolvedIcon = icon ?? Icons.info_outline_rounded;
        break;
      case ClBannerVariant.success:
        bg = cl.successContainer;
        fg = cl.onSuccessContainer;
        resolvedIcon = icon ?? Icons.check_circle_rounded;
        break;
      case ClBannerVariant.warning:
        bg = cl.warningContainer;
        fg = cl.onWarningContainer;
        resolvedIcon = icon ?? Icons.wifi_off_rounded;
        break;
      case ClBannerVariant.error:
        bg = cs.errorContainer;
        fg = cs.onErrorContainer;
        resolvedIcon = icon ?? Icons.error_outline_rounded;
        break;
      case ClBannerVariant.practical:
        bg = cl.accentContainer;
        fg = cs.onSurface;
        resolvedIcon = icon ?? Icons.backpack_outlined;
        break;
    }

    return Container(
      padding: const EdgeInsets.all(ClTokens.space5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(ClTokens.radiusLarge),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            resolvedIcon,
            size: 20,
            color: variant == ClBannerVariant.practical ? cl.accent : fg,
          ),
          const SizedBox(width: ClTokens.space4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: tt.labelMedium?.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (message != null && message!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    message!,
                    style: tt.bodySmall?.copyWith(
                      color: variant == ClBannerVariant.practical
                          ? cs.onSurfaceVariant
                          : fg.withValues(alpha: 0.9),
                    ),
                  ),
                ],
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: ClTokens.space3),
                  GestureDetector(
                    onTap: onAction,
                    child: Text(
                      actionLabel!,
                      style: tt.labelMedium?.copyWith(
                        color: fg,
                        decoration: TextDecoration.underline,
                        decorationColor: fg,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// =============================================================================
// 3.11 HOJA INFERIOR DE CONFIRMACIÓN (`comp.bottomSheet`)
// =============================================================================

/// Muestra una hoja inferior de confirmación donde la salida segura va en botón relleno
/// y la acción destructiva va escrita completa en rojo debajo (Sección 3.11).
Future<bool?> showClConfirmBottomSheet({
  required BuildContext context,
  required String title,
  required String description,
  required String safeButtonLabel,
  required String destructiveButtonLabel,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final tt = Theme.of(ctx).textTheme;
      return ClSwipeDownDismissible(
        child: Container(
        padding: const EdgeInsets.fromLTRB(
          ClTokens.space7,
          ClTokens.space4,
          ClTokens.space7,
          ClTokens.space8,
        ),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(ClTokens.radiusExtraLarge),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: ClTokens.space6),
              Text(
                title,
                style: tt.headlineSmall?.copyWith(color: cs.onSurface),
              ),
              const SizedBox(height: ClTokens.space3),
              Text(
                description,
                style: tt.bodyLarge?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: ClTokens.space7),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(safeButtonLabel),
              ),
              const SizedBox(height: ClTokens.space3),
              SizedBox(
                height: ClTokens.buttonHeightCompact,
                child: TextButton(
                  onPressed: () => Navigator.of(ctx).pop(true),
                  style: TextButton.styleFrom(
                    foregroundColor: cs.error,
                  ),
                  child: Text(
                    destructiveButtonLabel,
                    style: tt.labelLarge?.copyWith(color: cs.error),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      );
    },
  );
}

// =============================================================================
// 3.12 SELECTOR SEGMENTADO (`comp.segmentedButton`)
// =============================================================================

/// Selector segmentado en forma de píldora (`comp.segmentedButton`: alto 48, margen interno 4,
/// hasta 4 opciones; seleccionado en `surfaceContainerLowest` sobre riel `surfaceContainerHigh`).
class ClSegmentedControl<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T) labelBuilder;
  final ValueChanged<T> onChanged;

  const ClSegmentedControl({
    super.key,
    required this.values,
    required this.selected,
    required this.labelBuilder,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(ClTokens.radiusFull),
      ),
      child: Row(
        children: values.map((val) {
          final isSelected = val == selected;
          return Expanded(
            child: GestureDetector(
              onTap: () => onChanged(val),
              behavior: HitTestBehavior.opaque,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  color: isSelected ? cs.surfaceContainerLowest : Colors.transparent,
                  borderRadius: BorderRadius.circular(ClTokens.radiusFull),
                  boxShadow: isSelected ? ClTokens.elevationLevel1(isDark) : null,
                ),
                alignment: Alignment.center,
                child: Text(
                  labelBuilder(val),
                  style: tt.labelMedium?.copyWith(
                    color: isSelected ? cs.onSurface : cs.onSurfaceVariant,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// =============================================================================
// 3.8 FILTROS (`comp.chip`) Y SELECTOR DE DÍAS (`comp.dayPicker`)
// =============================================================================

/// Píldora de filtro de 40 px de alto (`comp.chip`).
/// Activo va relleno en `primary` con texto `onPrimary`; inactivo en `surfaceContainerLow` con borde.
class ClFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  const ClFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: ClTokens.minTouchTarget),
        child: Align(
          widthFactor: 1.0,
          heightFactor: 1.0,
          alignment: Alignment.center,
          child: Material(
            color: selected ? cs.primary : cs.surfaceContainerLow,
            shape: StadiumBorder(
              side: selected
                  ? BorderSide.none
                  : BorderSide(color: cs.outlineVariant, width: 1),
            ),
            child: InkWell(
              onTap: onTap,
              customBorder: const StadiumBorder(),
              child: Container(
                height: 40,
                padding: const EdgeInsets.symmetric(horizontal: ClTokens.space5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      Icon(
                        icon,
                        size: 18,
                        color: selected ? cs.onPrimary : cs.onSurface,
                      ),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: tt.labelMedium?.copyWith(
                        color: selected ? cs.onPrimary : cs.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Selector de días de 64 px de alto, radio 16, cifras tabulares (`comp.dayPicker`).
/// Incluye auto-scroll animado horizontal y sincronización 1:1 en tiempo real (`pageProgress`)
/// con el carrusel de páginas tipo Instagram (`ClExpandableDayPageView`).
class ClDayPicker extends StatefulWidget {
  final List<DateTime> days;
  final DateTime selectedDay;
  final Set<String> daysWithClasses; // Formato 'yyyy-MM-dd'
  final ValueChanged<DateTime> onDaySelected;
  final ValueListenable<double>? pageProgress;

  const ClDayPicker({
    super.key,
    required this.days,
    required this.selectedDay,
    this.daysWithClasses = const {},
    required this.onDaySelected,
    this.pageProgress,
  });

  @override
  State<ClDayPicker> createState() => _ClDayPickerState();
}

class _ClDayPickerState extends State<ClDayPicker> {
  final ScrollController _scrollController = ScrollController();

  static const List<String> _shortWeekdays = [
    'Lun',
    'Mar',
    'Mié',
    'Jue',
    'Vie',
    'Sáb',
    'Dom',
  ];

  static const double _itemWidth = 56.0;
  static const double _itemGap = ClTokens.space3;

  String _key(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  @override
  void didUpdateWidget(covariant ClDayPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_sameDay(oldWidget.selectedDay, widget.selectedDay)) {
      _scrollToSelectedDay();
    }
  }

  void _scrollToSelectedDay() {
    if (!_scrollController.hasClients) return;
    final idx =
        widget.days.indexWhere((d) => _sameDay(d, widget.selectedDay));
    if (idx < 0) return;

    final pos = _scrollController.position;
    final viewport = pos.viewportDimension;
    final maxScroll = pos.maxScrollExtent;
    final current = pos.pixels;

    const step = _itemWidth + _itemGap;
    final itemLeft = idx * step;
    final itemRight = itemLeft + _itemWidth;
    const comfortPadding = 40.0;
    double targetOffset = current;

    if (itemLeft - comfortPadding < current) {
      targetOffset = itemLeft - comfortPadding;
    } else if (itemRight + comfortPadding > current + viewport) {
      targetOffset = itemRight + comfortPadding - viewport;
    } else {
      return;
    }

    targetOffset = targetOffset.clamp(0.0, maxScroll);
    if ((targetOffset - current).abs() < 2.0) return;

    _scrollController.animateTo(
      targetOffset,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Widget _buildPillList(BuildContext context, double? livePage) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SizedBox(
      height: 64,
      child: ListView.separated(
        controller: _scrollController,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        itemCount: widget.days.length,
        separatorBuilder: (_, __) => const SizedBox(width: ClTokens.space3),
        itemBuilder: (context, i) {
          final day = widget.days[i];
          // Si hay progreso continuo del PageView, interpolar 1:1 en tiempo real como Instagram
          final double selectionFactor = livePage != null
              ? (1.0 - (livePage - i).abs()).clamp(0.0, 1.0)
              : (_sameDay(day, widget.selectedDay) ? 1.0 : 0.0);
          final hasClass = widget.daysWithClasses.contains(_key(day));
          final weekdayLabel = _shortWeekdays[(day.weekday - 1).clamp(0, 6)];

          final bgColor = Color.lerp(
            cs.surfaceContainerLow,
            cs.primary,
            selectionFactor,
          )!;
          final weekdayColor = Color.lerp(
            cs.onSurfaceVariant,
            cs.onPrimary.withValues(alpha: 0.88),
            selectionFactor,
          )!;
          final numberColor = Color.lerp(
            cs.onSurface,
            cs.onPrimary,
            selectionFactor,
          )!;
          final dotColor = hasClass
              ? Color.lerp(cs.primary, cs.onPrimary, selectionFactor)!
              : Colors.transparent;

          return GestureDetector(
            onTap: () => widget.onDaySelected(day),
            child: Container(
              width: 56,
              height: 64,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(ClTokens.radiusLarge),
                boxShadow: ClTokens.elevationLevel1(isDark),
                border: selectionFactor < 0.25 && isDark
                    ? Border.all(color: Colors.white.withValues(alpha: 0.07))
                    : null,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    weekdayLabel,
                    style: tt.labelSmall?.copyWith(color: weekdayColor),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${day.day}',
                    style: context.clType.dataMedium.copyWith(
                      color: numberColor,
                      fontSize: 18,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final progress = widget.pageProgress;
    if (progress == null) {
      return _buildPillList(context, null);
    }
    return ValueListenableBuilder<double>(
      valueListenable: progress,
      builder: (context, pageVal, _) => _buildPillList(context, pageVal),
    );
  }
}

// =============================================================================
// 3.2 CAMPO DE TEXTO CON ETIQUETA SIEMPRE VISIBLE (`comp.textField`)
// =============================================================================

/// Campo de texto con la etiqueta arriba del campo y siempre a la vista (Sección 3.2).
class ClTextField extends StatelessWidget {
  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final String? helperText;
  final String? errorText;
  final IconData? prefixIcon;
  final Widget? suffixIcon;
  final TextInputType? keyboardType;
  final int? maxLength;
  final bool enabled;
  final ValueChanged<String>? onChanged;
  final String? Function(String?)? validator;

  const ClTextField({
    super.key,
    required this.label,
    this.controller,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.keyboardType,
    this.maxLength,
    this.enabled = true,
    this.onChanged,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: tt.labelMedium?.copyWith(
            color: enabled ? cs.onSurface : cs.onSurface.withValues(alpha: 0.38),
          ),
        ),
        const SizedBox(height: ClTokens.space3),
        TextFormField(
          controller: controller,
          enabled: enabled,
          keyboardType: keyboardType,
          maxLength: maxLength,
          onChanged: onChanged,
          validator: validator,
          style: context.clType.fieldText.copyWith(
            color: enabled ? cs.onSurface : cs.onSurface.withValues(alpha: 0.38),
          ),
          decoration: InputDecoration(
            hintText: hintText,
            counterText: '',
            prefixIcon: prefixIcon != null
                ? Icon(prefixIcon, size: 22, color: cs.onSurfaceVariant)
                : null,
            suffixIcon: suffixIcon,
            errorText: errorText,
            errorMaxLines: 4,
          ),
        ),
        if (helperText != null && (errorText == null || errorText!.isEmpty)) ...[
          const SizedBox(height: 6),
          Text(
            helperText!,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

// =============================================================================
// 4.1 ESTADOS DE PANTALLA (Esqueleto y Estado Vacío)
// =============================================================================

/// Bloque esqueleto con pulso animado en `surfaceContainerHigh` para estados de carga
/// (Sección 4.1 y 7.1: "Mientras carga, la forma del contenido en gris. Nunca una pantalla en blanco").
class ClSkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;

  const ClSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = ClTokens.radiusLargeIncreased,
  });

  @override
  State<ClSkeletonBox> createState() => _ClSkeletonBoxState();
}

class _ClSkeletonBoxState extends State<ClSkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;

    if (disableAnimations) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: cs.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      );
    }

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = Curves.easeInOut.transform(_controller.value);
        final color = Color.lerp(
          cs.surfaceContainerHigh,
          cs.surfaceContainerHigh.withValues(alpha: 0.45),
          t,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        );
      },
    );
  }
}

/// Tarjeta blanca/oscura (`surfaceContainerLow`) con bloques internos en esqueleto (`surfaceContainerHigh`)
/// tal como muestra la Pantalla 7.1 de Hood ("Salud · cargando").
class ClSkeletonCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? height;

  const ClSkeletonCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ClTokens.space5),
    this.height,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ClCard(
        padding: padding,
        child: child,
      ),
    );
  }
}

// =============================================================================
// 2.3 CARNET DIGITAL (Hoja inferior / Modal con QR)
// =============================================================================

/// Muestra la hoja inferior del Carnet Digital del socio (Sección 2.3 del Flujo).
void showClCarnetSheet({
  required BuildContext context,
  required String fullName,
  required String memberNumber,
  required String roleLabel,
  required Widget qrWidget,
}) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    isDismissible: true,
    enableDrag: true,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      final cl = ctx.clColors;
      final tt = Theme.of(ctx).textTheme;

      return ClSwipeDownDismissible(
        child: Container(
        padding: const EdgeInsets.fromLTRB(
          ClTokens.space7,
          ClTokens.space4,
          ClTokens.space7,
          ClTokens.space8,
        ),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(ClTokens.radiusExtraLarge),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 32,
                height: 4,
                decoration: BoxDecoration(
                  color: cs.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: ClTokens.space6),
              Text(
                'CARNET DIGITAL',
                style: ctx.clType.eyebrow.copyWith(color: cl.accent),
              ),
              const SizedBox(height: ClTokens.space2),
              Text(
                fullName,
                textAlign: TextAlign.center,
                style: tt.headlineSmall?.copyWith(color: cs.onSurface),
              ),
              const SizedBox(height: 4),
              Text(
                '$roleLabel · $memberNumber',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: ClTokens.space6),
              Container(
                padding: const EdgeInsets.all(ClTokens.space6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(ClTokens.radiusLargeIncreased),
                  border: Border.all(color: cs.outlineVariant),
                ),
                child: qrWidget,
              ),
              const SizedBox(height: ClTokens.space5),
              Text(
                'Muéstralo en recepción y en servicio médico.',
                textAlign: TextAlign.center,
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: ClTokens.space2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wb_sunny_outlined, size: 16, color: cs.onSurfaceVariant),
                  const SizedBox(width: 6),
                  Text(
                    'El brillo sube mientras está abierto',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      );
    },
  );
}

/// Contenedor envolvente para `ModalBottomSheet` con scroll interno que garantiza
/// que deslizar hacia abajo (tanto desde el encabezado como al llegar al tope del
/// contenido desplazable) arrastre y cierre el bottom sheet con fluidez.
class ClSwipeDownDismissible extends StatefulWidget {
  final Widget child;
  final VoidCallback? onDismiss;

  const ClSwipeDownDismissible({
    super.key,
    required this.child,
    this.onDismiss,
  });

  @override
  State<ClSwipeDownDismissible> createState() => _ClSwipeDownDismissibleState();
}

class _ClSwipeDownDismissibleState extends State<ClSwipeDownDismissible> {
  double _dragOffset = 0.0;
  double? _pointerStartY;
  bool _atTopOfScroll = true;
  bool _isDraggingSheet = false;

  void _dismiss() {
    if (widget.onDismiss != null) {
      widget.onDismiss!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis == Axis.vertical) {
          _atTopOfScroll = notification.metrics.pixels <= 0.5;
        }
        return false;
      },
      child: Listener(
        onPointerDown: (e) {
          _pointerStartY = e.position.dy;
          _isDraggingSheet = false;
        },
        onPointerMove: (e) {
          final startY = _pointerStartY;
          if (startY == null) return;
          final dy = e.position.dy - startY;
          if (dy > 6 && (_atTopOfScroll || _isDraggingSheet)) {
            _isDraggingSheet = true;
            setState(() {
              _dragOffset = dy.clamp(0.0, 420.0);
            });
          } else if (_isDraggingSheet && dy <= 0) {
            setState(() {
              _dragOffset = 0.0;
            });
          }
        },
        onPointerUp: (_) {
          if (_isDraggingSheet) {
            if (_dragOffset > 68) {
              _dismiss();
              return;
            }
            setState(() {
              _dragOffset = 0.0;
              _isDraggingSheet = false;
            });
          }
          _pointerStartY = null;
        },
        onPointerCancel: (_) {
          if (_dragOffset != 0) {
            setState(() {
              _dragOffset = 0.0;
              _isDraggingSheet = false;
            });
          }
          _pointerStartY = null;
        },
        child: AnimatedContainer(
          duration: _isDraggingSheet
              ? Duration.zero
              : const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, _dragOffset, 0),
          child: widget.child,
        ),
      ),
    );
  }
}

/// Física de paginación tipo carrusel de Instagram:
/// - Seguimiento 1:1 exacto al dedo, sin desfase ni rebote gomoso intermedio.
/// - Resorte crítico rápido y seco (`SpringDescription.withDampingRatio(ratio: 1.0, stiffness: 520)`)
///   para encajar la página de inmediato al soltar el dedo (~180 ms).
/// - `ClampingScrollPhysics` en los extremos para evitar arrastres desfasados fuera de rango.
class _ClInstagramCarouselScrollPhysics extends PageScrollPhysics {
  const _ClInstagramCarouselScrollPhysics({super.parent});

  @override
  _ClInstagramCarouselScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _ClInstagramCarouselScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  SpringDescription get spring => SpringDescription.withDampingRatio(
        mass: 0.8,
        stiffness: 520.0,
        ratio: 1.0,
      );

  @override
  double get minFlingVelocity => 140.0;

  @override
  double get minFlingDistance => 12.0;
}

/// Carrusel de días estilo Instagram (sincronizado 1:1 entre la tira de días y los horarios):
/// - Cero `setState` durante el arrastre: `ClDayPicker` interpola el indicador del día activo
///   cuadro a cuadro al mismo ritmo del dedo.
/// - Cuando `minViewportHeight` es mayor a 0 (o usando la altura máxima registrada), mantiene
///   una altura de página estable al deslizar entre un día con 5 horarios y uno con 2 horarios,
///   eliminando cualquier salto vertical o encogimiento brusco de la pantalla.
class ClExpandableDayPageView extends StatefulWidget {
  final List<DateTime> days;
  final DateTime selectedDay;
  final ValueChanged<DateTime> onDayChanged;
  final Widget Function(BuildContext context, DateTime day, int index)
      dayBuilder;
  final double initialEstimatedHeight;
  final double minViewportHeight;
  final bool stabilizeHeightAcrossPages;
  final ValueNotifier<double>? pageProgressNotifier;

  const ClExpandableDayPageView({
    super.key,
    required this.days,
    required this.selectedDay,
    required this.onDayChanged,
    required this.dayBuilder,
    this.initialEstimatedHeight = 260.0,
    this.minViewportHeight = 0.0,
    this.stabilizeHeightAcrossPages = true,
    this.pageProgressNotifier,
  });

  @override
  State<ClExpandableDayPageView> createState() =>
      _ClExpandableDayPageViewState();
}

class _ClExpandableDayPageViewState extends State<ClExpandableDayPageView> {
  late final PageController _pageController;
  late final ValueNotifier<double> _internalPageNotifier;
  final ValueNotifier<int> _heightRevision = ValueNotifier<int>(0);
  final Map<int, double> _pageHeights = {};
  bool _isProgrammaticJump = false;

  ValueNotifier<double> get _activePageNotifier =>
      widget.pageProgressNotifier ?? _internalPageNotifier;

  static bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  int _selectedIndex() {
    final idx =
        widget.days.indexWhere((d) => _sameDay(d, widget.selectedDay));
    return idx >= 0 ? idx : 0;
  }

  @override
  void initState() {
    super.initState();
    final initial = _selectedIndex();
    _internalPageNotifier = ValueNotifier<double>(initial.toDouble());
    if (widget.pageProgressNotifier != null) {
      widget.pageProgressNotifier!.value = initial.toDouble();
    }
    _pageController = PageController(initialPage: initial)
      ..addListener(_handlePageScroll);
  }

  void _handlePageScroll() {
    if (!_pageController.hasClients) return;
    final page = _pageController.page;
    if (page == null) return;
    _activePageNotifier.value = page;
  }

  @override
  void didUpdateWidget(covariant ClExpandableDayPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.days.length != oldWidget.days.length) {
      _pageHeights.removeWhere((k, _) => k >= widget.days.length);
    }
    if (!_sameDay(oldWidget.selectedDay, widget.selectedDay) &&
        _pageController.hasClients) {
      final targetIdx = _selectedIndex();
      final livePage = _pageController.page ?? _activePageNotifier.value;
      // Si el PageView ya está en esa página (o aterrizando en ella tras un swipe), NO interrumpir su física
      if ((livePage - targetIdx).abs() > 0.05 && !_isProgrammaticJump) {
        _isProgrammaticJump = true;
        final currentPage = livePage.round();
        final distance = (targetIdx - currentPage).abs();
        if (distance > 2) {
          final neighbor =
              targetIdx > currentPage ? targetIdx - 1 : targetIdx + 1;
          _pageController.jumpToPage(neighbor);
        }
        _pageController
            .animateToPage(
              targetIdx,
              duration: const Duration(milliseconds: 220),
              curve: Curves.fastOutSlowIn,
            )
            .whenComplete(() {
          _isProgrammaticJump = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _pageController
      ..removeListener(_handlePageScroll)
      ..dispose();
    _internalPageNotifier.dispose();
    _heightRevision.dispose();
    super.dispose();
  }

  void _onChildHeightMeasured(int index, double height) {
    if (height <= 0) return;
    final prev = _pageHeights[index];
    if (prev == null || (prev - height).abs() > 0.5) {
      _pageHeights[index] = height;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _heightRevision.value++;
        }
      });
    }
  }

  double _resolvedViewportHeight(double pageValue) {
    if (widget.days.isEmpty) return 0.0;
    final floorHeight = widget.minViewportHeight > 0
        ? widget.minViewportHeight
        : 0.0;

    if (widget.stabilizeHeightAcrossPages) {
      // Mantener un lienzo estable (máximo entre las páginas conocidas, la altura inicial
      // calculada con el día de más horarios y el alto mínimo del viewport restante)
      // para que deslizar de 5 horarios a 2 horarios jamás encoja ni sacuda la pantalla.
      double maxKnown = widget.initialEstimatedHeight;
      if (floorHeight > maxKnown) {
        maxKnown = floorHeight;
      }
      for (final h in _pageHeights.values) {
        if (h > maxKnown) {
          maxKnown = h;
        }
      }
      return maxKnown;
    }

    final maxIdx = widget.days.length - 1;
    final clamped = pageValue.clamp(0.0, maxIdx.toDouble());
    final lower = clamped.floor();
    final upper = clamped.ceil();
    final t = clamped - lower;

    final fallback =
        _pageHeights[_selectedIndex()] ?? widget.initialEstimatedHeight;
    final hLower = _pageHeights[lower] ?? fallback;
    final hUpper = _pageHeights[upper] ?? hLower;
    final interp = hLower + (hUpper - hLower) * t;
    return interp > floorHeight ? interp : floorHeight;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.days.isEmpty) return const SizedBox.shrink();

    // Construir el PageView una sola vez como `child` estático de AnimatedBuilder
    // para que el contenedor interpolador de altura jamás reconstruya las tarjetas durante el swipe.
    final pageViewChild = PageView.builder(
      controller: _pageController,
      itemCount: widget.days.length,
      padEnds: false,
      allowImplicitScrolling: true,
      physics: const _ClInstagramCarouselScrollPhysics(
        parent: ClampingScrollPhysics(),
      ),
      onPageChanged: (index) {
        if (_isProgrammaticJump) return;
        if (index >= 0 &&
            index < widget.days.length &&
            !_sameDay(widget.days[index], widget.selectedDay)) {
          widget.onDayChanged(widget.days[index]);
        }
      },
      itemBuilder: (context, index) {
        final day = widget.days[index];
        return OverflowBox(
          minHeight: 0,
          maxHeight: double.infinity,
          alignment: Alignment.topCenter,
          child: _ClMeasuredDayPage(
            key: ValueKey<String>(
              '${day.year}-${day.month}-${day.day}-$index',
            ),
            onHeightChanged: (h) => _onChildHeightMeasured(index, h),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0),
              child: widget.dayBuilder(context, day, index),
            ),
          ),
        );
      },
    );

    return AnimatedBuilder(
      animation: Listenable.merge([_activePageNotifier, _heightRevision]),
      child: pageViewChild,
      builder: (context, child) {
        final h = _resolvedViewportHeight(_activePageNotifier.value);
        return SizedBox(
          height: h,
          child: child,
        );
      },
    );
  }
}

class _ClMeasuredDayPage extends StatefulWidget {
  final Widget child;
  final ValueChanged<double> onHeightChanged;

  const _ClMeasuredDayPage({
    super.key,
    required this.child,
    required this.onHeightChanged,
  });

  @override
  State<_ClMeasuredDayPage> createState() => _ClMeasuredDayPageState();
}

class _ClMeasuredDayPageState extends State<_ClMeasuredDayPage> {
  final GlobalKey _boxKey = GlobalKey();
  double? _lastHeight;

  void _measure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final renderObj = _boxKey.currentContext?.findRenderObject();
      if (renderObj is RenderBox && renderObj.hasSize) {
        final h = renderObj.size.height;
        if (h > 0 && (_lastHeight == null || (_lastHeight! - h).abs() > 0.5)) {
          _lastHeight = h;
          widget.onHeightChanged(h);
        }
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(covariant _ClMeasuredDayPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _measure();
  }

  @override
  Widget build(BuildContext context) {
    _measure();
    return NotificationListener<SizeChangedLayoutNotification>(
      onNotification: (_) {
        _measure();
        return false;
      },
      child: SizeChangedLayoutNotifier(
        child: KeyedSubtree(
          key: _boxKey,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Tira horizontal rápida de filtro por profesor ("Todos" + cada profesor con su conteo de horarios)
/// que se muestra debajo de `ClDayPicker` solo cuando el día tiene más de 1 profesor.
class ClProfessorFilterBar extends StatelessWidget {
  final Map<String, int> professorCounts;
  final String? selectedProfessor;
  final int totalSchedulesCount;
  final ValueChanged<String?> onSelected;

  const ClProfessorFilterBar({
    super.key,
    required this.professorCounts,
    required this.selectedProfessor,
    required this.totalSchedulesCount,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final sortedProfs = professorCounts.keys.toList()..sort();

    Widget buildChip({
      required String label,
      required int count,
      required bool selected,
      required VoidCallback onTap,
      IconData? leadingIcon,
    }) {
      return Material(
        color: selected ? cs.primary : cs.surfaceContainerLow,
        shape: StadiumBorder(
          side: selected
              ? BorderSide.none
              : BorderSide(color: cs.outlineVariant),
        ),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leadingIcon != null) ...[
                  Icon(
                    leadingIcon,
                    size: 15,
                    color: selected ? cs.onPrimary : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 5),
                ],
                Text(
                  label,
                  style: tt.labelMedium?.copyWith(
                    color: selected ? cs.onPrimary : cs.onSurface,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? cs.onPrimary.withValues(alpha: 0.20)
                        : cs.surfaceContainerHighest.withValues(alpha: 0.75),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$count',
                    style: tt.labelSmall?.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? cs.onPrimary : cs.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: [
          buildChip(
            label: 'Todos los profesores',
            count: totalSchedulesCount,
            selected: selectedProfessor == null,
            leadingIcon: Icons.people_outline_rounded,
            onTap: () => onSelected(null),
          ),
          for (final prof in sortedProfs) ...[
            const SizedBox(width: 8),
            buildChip(
              label: prof,
              count: professorCounts[prof] ?? 0,
              selected: selectedProfessor == prof,
              onTap: () =>
                  onSelected(selectedProfessor == prof ? null : prof),
            ),
          ],
        ],
      ),
    );
  }
}

/// Delegate para fijar (`SliverPersistentHeader(pinned: true)`) el bloque de calendario
/// y filtro de profesores en la parte superior al hacer scroll por muchos horarios.
class ClStickyHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double extentHeight;
  final Widget Function(BuildContext context, bool isPinned) builder;

  const ClStickyHeaderDelegate({
    required this.extentHeight,
    required this.builder,
  });

  @override
  double get minExtent => extentHeight;

  @override
  double get maxExtent => extentHeight;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final isPinned = shrinkOffset > 0.0 || overlapsContent;
    return ClipRect(
      child: SizedBox.expand(
        child: builder(context, isPinned),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant ClStickyHeaderDelegate oldDelegate) {
    return true;
  }
}
