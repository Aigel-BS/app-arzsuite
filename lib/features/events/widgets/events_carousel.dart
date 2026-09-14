import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:app_arzsuite/features/events/providers/events_provider.dart';
import 'package:app_arzsuite/core/theme/app_theme.dart';
import 'package:intl/intl.dart';
import 'package:app_arzsuite/features/events/models/institutional_event.dart';
import 'package:app_arzsuite/features/events/views/event_detail_view.dart';

class EventsCarousel extends ConsumerWidget {
  const EventsCarousel({super.key});

  void _showFilterBottomSheet(BuildContext context, WidgetRef ref, List<InstitutionalEvent> allEvents) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Extract unique locations from all events
    final locations = allEvents
        .map((e) => e.locationName?.trim())
        .where((loc) => loc != null && loc.isNotEmpty)
        .cast<String>()
        .toSet()
        .toList();

    showModalBottomSheet(
      context: context,
      backgroundColor: isDark ? AppTheme.neutral900 : Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) {
        return Consumer(
          builder: (context, ref, _) {
            final filters = ref.watch(eventFiltersProvider);
            final filterNotifier = ref.read(eventFiltersProvider.notifier);

            // Custom chip builder for Pinterest style
            Widget buildPill(String text, bool isSelected, VoidCallback onTap) {
              return GestureDetector(
                onTap: onTap,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                  decoration: BoxDecoration(
                    color: isSelected 
                        ? AppTheme.primaryColor
                        : (isDark ? Colors.white10 : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Text(
                    text,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                      color: isSelected 
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.black87),
                    ),
                  ),
                ),
              );
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Drag handle
                    Center(
                      child: Container(
                        width: 40,
                        height: 5,
                        margin: const EdgeInsets.only(bottom: 24),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white24 : Colors.black12,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    
                    // Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const Text(
                          'Filtros',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        if (filters.isActive)
                          GestureDetector(
                            onTap: () => filterNotifier.state = EventFilters(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Borrar',
                                style: TextStyle(
                                  color: Colors.redAccent,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Location Filter
                    Text(
                      'Sede',
                      style: TextStyle(
                        fontSize: 16, 
                        fontWeight: FontWeight.bold, 
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        buildPill(
                          'Todas', 
                          filters.location == null, 
                          () => filterNotifier.state = filters.copyWith(clearLocation: true),
                        ),
                        ...locations.map((loc) => buildPill(
                          loc, 
                          filters.location == loc, 
                          () => filterNotifier.state = filters.copyWith(location: loc),
                        )),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Cost Filter
                    Text(
                      'Costo',
                      style: TextStyle(
                        fontSize: 16, 
                        fontWeight: FontWeight.bold, 
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        buildPill('Todos', filters.costFilter == 'all', () => filterNotifier.state = filters.copyWith(costFilter: 'all')),
                        buildPill('Gratuitos', filters.costFilter == 'free', () => filterNotifier.state = filters.copyWith(costFilter: 'free')),
                        buildPill('Con costo', filters.costFilter == 'paid', () => filterNotifier.state = filters.copyWith(costFilter: 'paid')),
                      ],
                    ),
                    const SizedBox(height: 32),

                    // Date Filter
                    Text(
                      'Fecha',
                      style: TextStyle(
                        fontSize: 16, 
                        fontWeight: FontWeight.bold, 
                        color: isDark ? Colors.white : Colors.black,
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      onTap: () async {
                        final pickedDate = await showDatePicker(
                          context: context,
                          initialDate: filters.date ?? DateTime.now(),
                          firstDate: DateTime(2020),
                          lastDate: DateTime(2030),
                          builder: (context, child) {
                            return Theme(
                              data: Theme.of(context).copyWith(
                                colorScheme: ColorScheme.light(
                                  primary: AppTheme.primaryColor,
                                  onPrimary: Colors.white,
                                  onSurface: isDark ? Colors.white : Colors.black,
                                ),
                              ),
                              child: child!,
                            );
                          },
                        );
                        if (pickedDate != null) {
                          filterNotifier.state = filters.copyWith(date: pickedDate);
                        }
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                        decoration: BoxDecoration(
                          color: filters.date != null 
                              ? AppTheme.primaryColor
                              : (isDark ? Colors.white10 : Colors.grey.shade100),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              filters.date == null 
                                  ? 'Cualquier fecha' 
                                  : DateFormat('dd MMMM yyyy', 'es_MX').format(filters.date!),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: filters.date != null ? FontWeight.bold : FontWeight.w600,
                                color: filters.date != null
                                    ? Colors.white
                                    : (isDark ? Colors.white70 : Colors.black87),
                              ),
                            ),
                            if (filters.date != null)
                              GestureDetector(
                                onTap: () => filterNotifier.state = filters.copyWith(clearDate: true),
                                child: Container(
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    color: Colors.white24,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.close, 
                                    size: 16, 
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            else
                              Icon(
                                Icons.calendar_today_rounded, 
                                size: 20, 
                                color: isDark ? Colors.white54 : Colors.black54,
                              ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            );
          }
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filteredEventsAsync = ref.watch(filteredEventsProvider);
    final allEventsAsync = ref.watch(institutionalEventsProvider);
    final filters = ref.watch(eventFiltersProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return allEventsAsync.when(
      data: (allEvents) {
        if (allEvents.isEmpty) {
          return const SizedBox.shrink(); // No events at all, hide section
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingLarge),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'EVENTOS',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: AppTheme.primaryColor,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                  ),
                  Stack(
                    children: [
                      IconButton(
                        icon: Icon(
                          Icons.filter_list_rounded, 
                          color: filters.isActive ? AppTheme.primaryColor : Colors.grey,
                        ),
                        onPressed: () => _showFilterBottomSheet(context, ref, allEvents),
                      ),
                      if (filters.isActive)
                        Positioned(
                          right: 8,
                          top: 8,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: const BoxDecoration(
                              color: Colors.redAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            filteredEventsAsync.when(
              data: (filteredEvents) {
                if (filteredEvents.isEmpty) {
                  return Container(
                    height: 200,
                    width: double.infinity,
                    margin: const EdgeInsets.symmetric(horizontal: AppTheme.spacingLarge),
                    decoration: BoxDecoration(
                      color: isDark ? AppTheme.neutral800 : AppTheme.neutral200,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.event_busy_rounded, size: 48, color: Colors.grey),
                        const SizedBox(height: 12),
                        const Text(
                          'No hay eventos que coincidan',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        TextButton(
                          onPressed: () {
                            ref.read(eventFiltersProvider.notifier).state = EventFilters();
                          },
                          child: const Text('Limpiar filtros'),
                        ),
                      ],
                    ),
                  );
                }

                return SizedBox(
                  height: 200,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingLarge),
                    itemCount: filteredEvents.length,
                    itemBuilder: (context, index) {
                      final event = filteredEvents[index];
                      
                      String dayStr = '';
                      String monthStr = '';
                      String timeStr = '';
                      if (event.startDate != null) {
                        try {
                          final DateTime dt = DateTime.parse(event.startDate!).toLocal();
                          dayStr = DateFormat('dd').format(dt);
                          monthStr = DateFormat('MMM').format(dt).toUpperCase();
                          timeStr = '${DateFormat('HH:mm').format(dt)} hrs';
                        } catch (e) {
                          dayStr = '--';
                          monthStr = '---';
                        }
                      }

                      return GestureDetector(
                        onTap: () {
                          Navigator.push(
                            context,
                            PageRouteBuilder(
                              transitionDuration: const Duration(milliseconds: 350),
                              reverseTransitionDuration: const Duration(milliseconds: 300),
                              pageBuilder: (context, animation, secondaryAnimation) => EventDetailView(
                                event: event,
                                isDark: isDark,
                              ),
                              transitionsBuilder: (context, animation, secondaryAnimation, child) {
                                const begin = Offset(0.0, 1.0);
                                const end = Offset.zero;
                                const curve = Curves.easeOutQuint;

                                final tween = Tween(begin: begin, end: end).chain(CurveTween(curve: curve));

                                return SlideTransition(
                                  position: animation.drive(tween),
                                  child: child,
                                );
                              },
                            ),
                          );
                        },
                        child: Container(
                        width: 280,
                        margin: const EdgeInsets.only(right: 16),
                        decoration: BoxDecoration(
                          color: isDark ? AppTheme.neutral800 : AppTheme.neutral200,
                          borderRadius: BorderRadius.circular(24),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.4 : 0.1),
                              blurRadius: 15,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              if (event.bannerImageUrl != null && event.bannerImageUrl!.isNotEmpty)
                                Image.network(
                                  event.bannerImageUrl!.startsWith('http') 
                                      ? event.bannerImageUrl! 
                                      : 'https://ecosistema-centro.ddev.site${event.bannerImageUrl}',
                                  fit: BoxFit.cover,
                                  errorBuilder: (context, error, stackTrace) => _FallbackBackground(isDark: isDark),
                                )
                              else
                                _FallbackBackground(isDark: isDark),

                              Positioned(
                                bottom: 0,
                                left: 0,
                                right: 0,
                                height: 120,
                                child: Container(
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        Colors.transparent,
                                        Colors.black.withValues(alpha: 0.6),
                                        Colors.black.withValues(alpha: 0.9),
                                      ],
                                    ),
                                  ),
                                ),
                              ),

                              if (dayStr.isNotEmpty && monthStr.isNotEmpty)
                                Positioned(
                                  top: 16,
                                  right: 16,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(12),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(alpha: 0.15),
                                          blurRadius: 10,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          dayStr,
                                          style: const TextStyle(
                                            color: Colors.black,
                                            fontSize: 20,
                                            fontWeight: FontWeight.w900,
                                            height: 1,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          monthStr,
                                          style: const TextStyle(
                                            color: Colors.black54,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              Positioned(
                                bottom: 20,
                                left: 16,
                                right: 16,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (event.eventType.isNotEmpty) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryColor.withValues(alpha: 0.8),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          event.eventType.toUpperCase(),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.bold,
                                            letterSpacing: 1,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                    ],
                                    Text(
                                      event.name,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w800,
                                        height: 1.2,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (timeStr.isNotEmpty || event.locationName != null) ...[
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          if (timeStr.isNotEmpty) ...[
                                            const Icon(Icons.access_time_rounded, size: 14, color: Colors.white70),
                                            const SizedBox(width: 4),
                                            Text(
                                              timeStr,
                                              style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                                            ),
                                            if (event.locationName != null)
                                              const Text('  •  ', style: TextStyle(color: Colors.white54, fontSize: 12)),
                                          ],
                                          if (event.locationName != null) ...[
                                            const Icon(Icons.location_on_rounded, size: 14, color: Colors.white70),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                event.locationName!,
                                                style: const TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ));
                    },
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, stack) => const SizedBox.shrink(),
            ),
          ],
        );
      },
      loading: () => const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppTheme.spacingLarge, vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (err, stack) => const SizedBox.shrink(),
    );
  }
}

class _FallbackBackground extends StatelessWidget {
  final bool isDark;
  
  const _FallbackBackground({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isDark 
              ? [const Color(0xFF2C3E50), const Color(0xFF000000)]
              : [AppTheme.secondaryColor, const Color(0xFF1E3A8A)], // Navy blue modern fallback gradient
        ),
      ),
      child: Center(
        child: Icon(
          Icons.event, 
          size: 64, 
          color: Colors.white.withValues(alpha: 0.2),
        ),
      ),
    );
  }
}
