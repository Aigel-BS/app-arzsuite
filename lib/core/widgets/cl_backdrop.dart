import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

/// Fondo degradado del Sistema de Diseño Centro Libanés (`sys.backdrop`).
///
/// - Modo claro ("Champaña intenso"): degradado vertical de `#D8BE84` a `#F5F0E7`
///   con tres resplandores radiales elípticos dorados.
/// - Modo oscuro ("Noche de cedro"): degradado vertical de `#132820` a `#0B1813`
///   con una luz dorada arriba a la derecha y dos luces verdes profundas.
class ClBackdrop extends StatelessWidget {
  final Widget? child;

  const ClBackdrop({super.key, this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      fit: StackFit.expand,
      children: [
        // 1. Degradado lineal vertical
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: isDark
                ? const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF132820),
                      Color(0xFF0F1F19),
                      Color(0xFF0B1813),
                    ],
                    stops: [0.0, 0.5, 1.0],
                  )
                : const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFFD8BE84),
                      Color(0xFFE2CFA2),
                      Color(0xFFE6D6B0),
                      Color(0xFFF1EADD),
                      Color(0xFFF5F0E7),
                    ],
                    stops: [0.0, 0.126, 0.342, 0.684, 1.0],
                  ),
          ),
        ),
        // 2. Tres luces radiales elípticas (sys.backdrop.*.glows)
        Positioned.fill(
          child: CustomPaint(
            painter: _BackdropGlowsPainter(isDark: isDark),
          ),
        ),
        if (child != null) child!,
      ],
    );
  }
}

class _GlowSpec {
  final Color color;
  final double opacity;
  final Offset center; // Fracción (0..1, 0..1)
  final Offset radius; // Fracción (rx, ry) del ancho y alto
  final double fadeAt;

  const _GlowSpec({
    required this.color,
    required this.opacity,
    required this.center,
    required this.radius,
    required this.fadeAt,
  });
}

class _BackdropGlowsPainter extends CustomPainter {
  final bool isDark;

  const _BackdropGlowsPainter({required this.isDark});

  static const List<_GlowSpec> _lightGlows = [
    _GlowSpec(
      color: Color(0xFF968120),
      opacity: 0.34,
      center: Offset(1.0, 0.0),
      radius: Offset(0.9, 0.26),
      fadeAt: 0.7,
    ),
    _GlowSpec(
      color: Color(0xFFC7A72D),
      opacity: 0.16,
      center: Offset(0.0, 0.3),
      radius: Offset(0.6, 0.18),
      fadeAt: 1.0,
    ),
    _GlowSpec(
      color: Color(0xFF968120),
      opacity: 0.14,
      center: Offset(0.0, 1.0),
      radius: Offset(0.75, 0.32),
      fadeAt: 1.0,
    ),
  ];

  static const List<_GlowSpec> _darkGlows = [
    _GlowSpec(
      color: Color(0xFFE4C375),
      opacity: 0.22,
      center: Offset(1.0, 0.0),
      radius: Offset(0.7, 0.4),
      fadeAt: 1.0,
    ),
    _GlowSpec(
      color: Color(0xFF2E7858),
      opacity: 0.40,
      center: Offset(0.0, 0.32),
      radius: Offset(0.65, 0.4),
      fadeAt: 1.0,
    ),
    _GlowSpec(
      color: Color(0xFF1E5A42),
      opacity: 0.30,
      center: Offset(0.6, 1.0),
      radius: Offset(0.8, 0.35),
      fadeAt: 1.0,
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final glows = isDark ? _darkGlows : _lightGlows;

    for (final g in glows) {
      final cx = g.center.dx * size.width;
      final cy = g.center.dy * size.height;
      final rx = math.max(1.0, g.radius.dx * size.width);
      final ry = math.max(1.0, g.radius.dy * size.height);

      canvas.save();
      canvas.translate(cx, cy);
      canvas.scale(rx, ry);

      final paint = Paint()
        ..shader = RadialGradient(
          colors: [
            g.color.withValues(alpha: g.opacity),
            g.color.withValues(alpha: 0.0),
          ],
          stops: [0.0, g.fadeAt],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1.0));

      canvas.drawRect(
        Rect.fromLTRB(
          -cx / rx,
          -cy / ry,
          (size.width - cx) / rx,
          (size.height - cy) / ry,
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _BackdropGlowsPainter oldDelegate) {
    return oldDelegate.isDark != isDark;
  }
}

/// Portada con foto (`comp.hero` · Sección 3.5 del Sistema de Diseño).
///
/// En sus últimos 100 puntos la foto se desvanece (`ShaderMask` con `BlendMode.dstIn`)
/// y deja ver el fondo `ClBackdrop`, de modo que foto y pantalla se leen como una sola pieza.
/// Lo que sigue debajo puede subir `overlapNext` (24 px) sobre el fundido.
class ClHeroCover extends StatelessWidget {
  final ImageProvider? image;
  final Widget? backgroundWidget;
  final double height;
  final String? greeting;
  final String? eyebrow;
  final Widget? topBadge;
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final bool fadeBottom;

  const ClHeroCover({
    super.key,
    this.image,
    this.backgroundWidget,
    this.height = ClTokens.heroHeight,
    this.greeting,
    this.eyebrow,
    this.topBadge,
    required this.title,
    this.subtitle,
    this.actions = const [],
    this.fadeBottom = true,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget photoLayer = Stack(
      fit: StackFit.expand,
      children: [
        if (backgroundWidget != null)
          backgroundWidget!
        else if (image != null)
          Image(
            image: image!,
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const _FallbackHeroBackground(),
          )
        else
          const _FallbackHeroBackground(),
        // Velo oscuro de arriba abajo, más cerrado en la zona del texto
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x660D1512),
                Color(0xA60D1512),
                Color(0xE00D1512),
                Color(0xCC0D1512),
              ],
              stops: [0.0, 0.45, 0.78, 1.0],
            ),
          ),
        ),
      ],
    );

    if (fadeBottom) {
      photoLayer = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (rect) {
          final h = rect.height;
          if (h <= ClTokens.heroFadeLength) {
            return const LinearGradient(
              colors: [Colors.black, Colors.transparent],
            ).createShader(rect);
          }
          final fadeStart = (h - ClTokens.heroFadeLength) / h;
          final fadeMid = (h - ClTokens.heroFadeLength / 2) / h;
          return LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [
              Colors.black,
              Colors.black,
              Color(0x8C000000), // 55 % (comp.hero.fadeMidOpacity)
              Colors.transparent,
            ],
            stops: [0.0, fadeStart, fadeMid, 1.0],
          ).createShader(rect);
        },
        child: photoLayer,
      );
    }

    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          photoLayer,
          Padding(
            padding: EdgeInsets.fromLTRB(
              ClTokens.marginCompact,
              height < 360 ? 64.0 : ClTokens.heroUnderTopBar,
              ClTokens.marginCompact,
              fadeBottom ? (height < 360 ? 36.0 : 52.0) : ClTokens.space7,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (greeting != null && greeting!.isNotEmpty) ...[
                  Text(
                    greeting!,
                    style: textTheme.bodySmall?.copyWith(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: ClTokens.space2),
                ],
                if (topBadge != null) ...[
                  topBadge!,
                  const SizedBox(height: ClTokens.space3),
                ],
                if (eyebrow != null && eyebrow!.isNotEmpty) ...[
                  Text(
                    eyebrow!.toUpperCase(),
                    style: context.clType.eyebrow.copyWith(
                      color: const Color(0xFFE0C563), // Dorado claro sobre foto oscura
                    ),
                  ),
                  const SizedBox(height: ClTokens.space2),
                ],
                Text(
                  title,
                  style: textTheme.displaySmall?.copyWith(
                    color: Colors.white,
                  ),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: ClTokens.space3),
                  Text(
                    subtitle!,
                    style: textTheme.bodyMedium?.copyWith(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: ClTokens.space5),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (int i = 0; i < actions.length; i++) ...[
                        if (i > 0) const SizedBox(width: ClTokens.space4),
                        Flexible(child: actions[i]),
                      ],
                    ],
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

class _FallbackHeroBackground extends StatelessWidget {
  const _FallbackHeroBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1F3A2E),
            Color(0xFF2B483D),
            Color(0xFF3E3400),
          ],
        ),
      ),
    );
  }
}

/// Collage fotográfico inclinado del club para la pantalla 1.1 Bienvenida (Entregable 2 · Flujo p. 8 y p. 24).
///
/// El activo `assets/images/login_welcome_collage.png` conserva canales alfa transparentes en las calles
/// entre mosaicos y en el fundido inferior, integrándose directamente sobre `ClBackdrop` en claro y oscuro.
class ClWelcomeCollage extends StatelessWidget {
  const ClWelcomeCollage({super.key});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) {
        return const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.black,
            Colors.black,
            Colors.transparent,
          ],
          stops: [0.0, 0.92, 1.0],
        ).createShader(rect);
      },
      child: Image.asset(
        'assets/images/login_welcome_collage.png',
        width: double.infinity,
        height: double.infinity,
        fit: BoxFit.cover,
        alignment: Alignment.topCenter,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// Botón compacto para usar sobre la portada con foto (Sección 3.1 / 3.5).
class ClHeroButton extends StatelessWidget {
  final String label;
  final VoidCallback onPressed;
  final bool isPrimary;

  const ClHeroButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isPrimary = true,
  });

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: ClTokens.buttonHeightCompact,
        minWidth: 118,
      ),
      child: SizedBox(
        height: ClTokens.buttonHeightCompact,
        child: Material(
          color: isPrimary
              ? Colors.white
              : Colors.white.withValues(alpha: 0.18),
          shape: StadiumBorder(
            side: isPrimary
                ? BorderSide.none
                : BorderSide(
                    color: Colors.white.withValues(alpha: 0.35),
                    width: 1,
                  ),
          ),
          child: InkWell(
            onTap: onPressed,
            customBorder: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ClTokens.buttonPaddingX,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelLarge?.copyWith(
                      color: isPrimary ? const Color(0xFF1D1B16) : Colors.white,
                      fontSize: 15,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
