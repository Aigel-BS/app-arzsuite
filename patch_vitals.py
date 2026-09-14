import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

vitals_widget = """
  Widget _buildVitalsSection(VitalsData vitals, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4.0, bottom: 12.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('Últimos Signos Vitales', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              if (vitals.date != null)
                Text(vitals.date!, style: const TextStyle(fontSize: 12, color: AppTheme.neutral500)),
            ],
          ),
        ),
        Row(
          children: [
            if (vitals.frecuenciaCardiaca != null)
              Expanded(
                child: _buildVitalCard(
                  'Frecuencia Cardíaca',
                  '${vitals.frecuenciaCardiaca}',
                  'lpm',
                  Icons.favorite_rounded,
                  const Color(0xFFE4F0FB),
                  const Color(0xFF1E88E5),
                ),
              ),
            if (vitals.frecuenciaCardiaca != null && vitals.tensionArterial != null)
              const SizedBox(width: 12),
            if (vitals.tensionArterial != null)
              Expanded(
                child: _buildVitalCard(
                  'Tensión Arterial',
                  vitals.tensionArterial!,
                  'mmHg',
                  Icons.bloodtype_rounded,
                  const Color(0xFFFBE4E4),
                  const Color(0xFFE53935),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (vitals.peso != null)
              Expanded(
                child: _buildVitalCard(
                  'Peso',
                  '${vitals.peso}',
                  'kg',
                  Icons.monitor_weight_rounded,
                  const Color(0xFFE8F5E9),
                  const Color(0xFF43A047),
                ),
              ),
            if (vitals.peso != null && vitals.altura != null)
              const SizedBox(width: 12),
            if (vitals.altura != null)
              Expanded(
                child: _buildVitalCard(
                  'Altura',
                  '${vitals.altura}',
                  'm',
                  Icons.height_rounded,
                  const Color(0xFFFFF3E0),
                  const Color(0xFFFB8C00),
                ),
              ),
            if ((vitals.peso != null || vitals.altura != null) && vitals.glucosa != null)
              const SizedBox(width: 12),
            if (vitals.glucosa != null)
              Expanded(
                child: _buildVitalCard(
                  'Glucosa',
                  '${vitals.glucosa}',
                  'mg/dl',
                  Icons.water_drop_rounded,
                  const Color(0xFFF3E5F5),
                  const Color(0xFF8E24AA),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (vitals.temperatura != null)
              Expanded(
                child: _buildVitalCard(
                  'Temperatura',
                  '${vitals.temperatura}',
                  '°C',
                  Icons.thermostat_rounded,
                  const Color(0xFFFFF8E1),
                  const Color(0xFFFFB300),
                ),
              ),
            if (vitals.temperatura != null && vitals.saturacionOxigeno != null)
              const SizedBox(width: 12),
            if (vitals.saturacionOxigeno != null)
              Expanded(
                child: _buildVitalCard(
                  'Oxígeno',
                  '${vitals.saturacionOxigeno}',
                  '%',
                  Icons.air_rounded,
                  const Color(0xFFE0F7FA),
                  const Color(0xFF00ACC1),
                ),
              ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildVitalCard(String title, String value, String unit, IconData icon, Color bgColor, Color iconColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? iconColor.withOpacity(0.15) : bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppTheme.neutral300 : AppTheme.neutral700,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppTheme.neutral900,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppTheme.neutral400 : AppTheme.neutral600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
"""

if "_buildVitalCard" not in content:
    content = content.replace("  // --- TAB: EXPEDIENTE ---", vitals_widget + "\n  // --- TAB: EXPEDIENTE ---")

with open(file_path, 'w') as f:
    f.write(content)
