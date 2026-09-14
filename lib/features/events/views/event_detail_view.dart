import 'package:flutter/material.dart';
import 'package:app_arzsuite/features/events/models/institutional_event.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class EventDetailView extends StatelessWidget {
  final InstitutionalEvent event;
  final bool isDark;

  const EventDetailView({
    super.key,
    required this.event,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    String formattedDate = '';
    String timeStr = '';
    
    if (event.startDate != null) {
      try {
        final DateTime dt = DateTime.parse(event.startDate!).toLocal();
        formattedDate = DateFormat('EEEE, d MMMM yyyy', 'es_ES').format(dt);
        formattedDate = formattedDate[0].toUpperCase() + formattedDate.substring(1);
        timeStr = '${DateFormat('HH:mm').format(dt)} hrs';
      } catch (_) {}
    }

    final imageUrl = event.bannerImageUrl != null && event.bannerImageUrl!.isNotEmpty
        ? (event.bannerImageUrl!.startsWith('http')
            ? event.bannerImageUrl!
            : 'https://ecosistema-centro.ddev.site${event.bannerImageUrl}')
        : null;

    final Color bgColor = isDark ? AppTheme.neutral900 : Colors.white;
    final Color textColor = isDark ? Colors.white : AppTheme.neutral900;
    
    return Scaffold(
      backgroundColor: bgColor,
      body: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) {
          // Detectar overscroll hacia abajo (pull to dismiss)
          if (notification.metrics.axis == Axis.vertical && notification.metrics.pixels < -100) {
            // Navigator.maybePop para evitar múltiples pops
            Navigator.maybePop(context);
            return true;
          }
          return false;
        },
        child: Stack(
          children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Image Header (SliverAppBar)
              SliverAppBar(
                expandedHeight: MediaQuery.of(context).size.width * (9 / 16),
                pinned: false,
                stretch: true,
                backgroundColor: bgColor,
                automaticallyImplyLeading: false,
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.parallax,
                  stretchModes: const [StretchMode.zoomBackground],
                  background: imageUrl != null
                      ? Image.network(
                          imageUrl,
                          fit: BoxFit.cover,
                          alignment: Alignment.topCenter,
                        )
                      : Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                AppTheme.primaryColor,
                                AppTheme.primaryColor.withValues(alpha: 0.8),
                              ],
                            ),
                          ),
                          child: const Center(
                            child: Icon(Icons.event_rounded, size: 80, color: Colors.white24),
                          ),
                        ),
                ),
                bottom: PreferredSize(
                  preferredSize: const Size.fromHeight(30),
                  child: Container(
                    height: 30,
                    decoration: BoxDecoration(
                      color: bgColor,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
                    ),
                    child: Center(
                      child: Container(
                        margin: const EdgeInsets.only(top: 10),
                        width: 48,
                        height: 5,
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white30 : Colors.black12,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              
              // Contenido Scrolleable (Blanco)
              SliverToBoxAdapter(
                child: Container(
                  color: bgColor,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 120), // 120 de padding bottom para el botón flotante
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Etiqueta de Tipo de Evento
                      if (event.eventType.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            event.eventType.toUpperCase(),
                            style: TextStyle(
                              color: AppTheme.primaryColor,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      
                      // Título
                      Text(
                        event.name,
                        style: TextStyle(
                          color: textColor,
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          height: 1.1,
                          letterSpacing: -0.5,
                        ),
                      ),
                      
                      // Kicker
                      if (event.kicker != null && event.kicker!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          event.kicker!,
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],

                      // About Event
                      if (event.description != null && event.description!.trim().isNotEmpty) ...[
                        const SizedBox(height: 32),
                        Text(
                          'Acerca del Evento',
                          style: TextStyle(
                            color: textColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _ExpandableDescription(
                          text: event.description!.trim(),
                          isDark: isDark,
                        ),
                      ],

                      const SizedBox(height: 32),
                      
                      // Bento Cards
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          _BentoCard(
                            icon: Icons.calendar_today_rounded,
                            title: 'Cuándo',
                            subtitle: formattedDate.isNotEmpty ? '$formattedDate\n${timeStr.isNotEmpty ? timeStr : ''}' : 'Por definir',
                            isDark: isDark,
                            width: (MediaQuery.of(context).size.width - 60) / 2,
                          ),
                          
                          if (event.locationName != null || event.areaName != null)
                            _BentoCard(
                              icon: Icons.location_on_rounded,
                              title: 'Ubicación',
                              subtitle: [
                                if (event.locationName != null && event.locationName!.isNotEmpty) 'Sede: ${event.locationName!}',
                                if (event.areaName != null && event.areaName!.isNotEmpty) 'Área: ${event.areaName!}',
                              ].join('\n'),
                              isDark: isDark,
                              width: (MediaQuery.of(context).size.width - 60) / 2,
                            ),

                          if (event.eventModality != null || event.placeName != null)
                            _BentoCard(
                              icon: Icons.public_rounded,
                              title: 'Modalidad',
                              subtitle: '${event.eventModality != null ? event.eventModality!.toUpperCase() : 'PRESENCIAL'}\n${event.placeName ?? ''}',
                              isDark: isDark,
                              width: (MediaQuery.of(context).size.width - 60) / 2,
                            ),

                          if (event.maxCapacity != null || event.hasCost)
                            _BentoCard(
                              icon: Icons.confirmation_num_rounded,
                              title: 'Accesos',
                              subtitle: '${event.maxCapacity != null && event.maxCapacity! > 0 ? '${event.maxCapacity} lugares' : 'Cupo ilimitado'}\n${event.hasCost && event.cost != null && event.cost! > 0 ? '\$${NumberFormat('#,##0').format(event.cost)} MXN' : 'Gratuito'}',
                              isDark: isDark,
                              width: (MediaQuery.of(context).size.width - 60) / 2,
                            ),


                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          
          // Fixed Bottom Action Bar
          if (event.hasRegistration)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(24, 16, 24, MediaQuery.of(context).padding.bottom > 0 ? 32 : 24),
                decoration: BoxDecoration(
                  color: bgColor,
                  border: Border(
                    top: BorderSide(
                      color: isDark ? Colors.white10 : AppTheme.neutral200,
                      width: 1,
                    ),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: bgColor,
                      blurRadius: 15,
                      spreadRadius: 10,
                      offset: const Offset(0, -5),
                    ),
                  ],
                ),
                child: ElevatedButton(
                  onPressed: () async {
                    final url = Uri.parse('http://localhost:4200/eventos/landing/${event.id}');
                    if (await canLaunchUrl(url)) {
                      await launchUrl(url, mode: LaunchMode.externalApplication);
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryColor,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(100),
                    ),
                    elevation: 0,
                  ),
                  child: const Text(
                    'Ver más información',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),
            ),
          
          // Fixed Back Button
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            left: 16,
            child: CircleAvatar(
              backgroundColor: Colors.white,
              radius: 22,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.black, size: 20),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ],
      ),
      ),
    );
  }
}

class _BentoCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool isDark;
  final double width;
  final double? height;
  final Color? iconColor;

  const _BentoCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.isDark,
    required this.width,
    this.height,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.neutral800 : AppTheme.neutral100,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.black.withValues(alpha: 0.05),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: isDark ? Colors.black26 : Colors.white,
              borderRadius: BorderRadius.circular(14),
              boxShadow: [
                if (!isDark)
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.03),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
              ],
            ),
            child: Icon(
              icon,
              color: iconColor ?? AppTheme.primaryColor,
              size: 22,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: TextStyle(
              color: isDark ? Colors.white60 : AppTheme.neutral500,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subtitle,
            style: TextStyle(
              color: isDark ? Colors.white : AppTheme.neutral900,
              fontSize: 14,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandableDescription extends StatefulWidget {
  final String text;
  final bool isDark;

  const _ExpandableDescription({
    required this.text,
    required this.isDark,
  });

  @override
  State<_ExpandableDescription> createState() => _ExpandableDescriptionState();
}

class _ExpandableDescriptionState extends State<_ExpandableDescription> {
  bool _isExpanded = false;

  @override
  Widget build(BuildContext context) {
    final textStyle = TextStyle(
      color: widget.isDark ? Colors.white70 : AppTheme.neutral600,
      fontSize: 15,
      height: 1.5,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final span = TextSpan(text: widget.text, style: textStyle);
        final tp = TextPainter(
          text: span,
          maxLines: 2,
          textDirection: Directionality.of(context),
        );
        tp.layout(maxWidth: constraints.maxWidth);
        
        final isOverflowing = tp.didExceedMaxLines;

        if (!isOverflowing) {
          return Text(widget.text, style: textStyle);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedCrossFade(
              firstChild: Text(
                widget.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textStyle,
              ),
              secondChild: Text(
                widget.text,
                style: textStyle,
              ),
              crossFadeState: _isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
              duration: const Duration(milliseconds: 300),
              alignment: Alignment.topLeft,
            ),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () {
                setState(() {
                  _isExpanded = !_isExpanded;
                });
              },
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _isExpanded ? 'Mostrar menos' : 'Leer más',
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    _isExpanded ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.primaryColor,
                    size: 18,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
