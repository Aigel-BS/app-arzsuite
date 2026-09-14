import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

# Replace the condition in build()
content = content.replace("if (vitals != null) _buildVitalsSection(vitals, isDark),", "_buildVitalsSection(vitals, isDark),")

# Replace the method signature
content = content.replace("Widget _buildVitalsSection(VitalsData vitals, bool isDark)", "Widget _buildVitalsSection(VitalsData? vitals, bool isDark)")

# Replace the entire _buildVitalsSection method body using regex
old_section = re.search(r"Widget _buildVitalsSection\(VitalsData\? vitals, bool isDark\) \{.*?(?=\n\n  Widget _buildFamilySection)", content, re.DOTALL)
if not old_section:
    old_section = re.search(r"Widget _buildVitalsSection\(VitalsData\? vitals, bool isDark\) \{.*?(?=\n\n  Widget _buildInfoItem)", content, re.DOTALL)

if not old_section:
    old_section = re.search(r"Widget _buildVitalsSection\(VitalsData\? vitals, bool isDark\) \{.*?(?=\n\n  Widget _buildVitalCard)", content, re.DOTALL)

new_section = """Widget _buildVitalsSection(VitalsData? vitals, bool isDark) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkCardColor : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? AppTheme.darkBorderColor : AppTheme.neutral200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.monitor_heart_outlined, 
                      color: isDark ? Colors.white : AppTheme.neutral900, 
                      size: 20),
                  const SizedBox(width: 8),
                  Text('Signos Vitales', 
                      style: TextStyle(
                          fontSize: 16, 
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white : AppTheme.neutral900)),
                ],
              ),
              if (vitals?.date != null)
                Text('Última visita: ${vitals!.date!}', 
                    style: const TextStyle(fontSize: 12, color: AppTheme.neutral500)),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: _buildVitalCard(
                  'Temperatura',
                  vitals?.temperatura != null ? '${vitals!.temperatura}' : '--',
                  '°C',
                  Icons.thermostat_rounded,
                  const Color(0xFFFFF3E0),
                  const Color(0xFFE65100),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildVitalCard(
                  'Saturación O2',
                  vitals?.saturacionOxigeno != null ? '${vitals!.saturacionOxigeno}' : '--',
                  '%',
                  Icons.air_rounded,
                  const Color(0xFFE0F7FA),
                  const Color(0xFF006064),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildVitalCard(
                  'Frecuencia Resp.',
                  vitals?.frecuenciaRespiratoria != null ? '${vitals!.frecuenciaRespiratoria}' : '--',
                  'RPM',
                  Icons.water_drop_rounded,
                  const Color(0xFFF3E5F5),
                  const Color(0xFF6A1B9A),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildVitalCard(
                  'Frecuencia Cardíaca',
                  vitals?.frecuenciaCardiaca != null ? '${vitals!.frecuenciaCardiaca}' : '--',
                  'lpm',
                  Icons.favorite_rounded,
                  const Color(0xFFE4F0FB),
                  const Color(0xFF1E88E5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildVitalCard(
                  'Tensión Arterial',
                  vitals?.tensionArterial != null ? vitals!.tensionArterial! : '--',
                  'mmHg',
                  Icons.bloodtype_rounded,
                  const Color(0xFFFFEBEE),
                  const Color(0xFFD32F2F),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildVitalCard(
                  'Glucosa',
                  vitals?.glucosa != null ? '${vitals!.glucosa}' : '--',
                  'mg/dL',
                  Icons.science_rounded,
                  const Color(0xFFE8F5E9),
                  const Color(0xFF2E7D32),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildVitalCard(
                  'Peso',
                  vitals?.peso != null ? '${vitals!.peso}' : '--',
                  'kg',
                  Icons.monitor_weight_rounded,
                  const Color(0xFFF1F8E9),
                  const Color(0xFF558B2F),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildVitalCard(
                  'Altura',
                  vitals?.altura != null ? '${vitals!.altura}' : '--',
                  'm',
                  Icons.height_rounded,
                  const Color(0xFFFFFDE7),
                  const Color(0xFFFBC02D),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildVitalCard(
                  'IMC',
                  vitals?.imc != null ? '${vitals!.imc}' : '--',
                  '',
                  Icons.accessibility_new_rounded,
                  const Color(0xFFEFEBE9),
                  const Color(0xFF5D4037),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: const SizedBox(),
              ),
            ],
          ),
        ],
      ),
    );
  }"""

if old_section:
    content = content.replace(old_section.group(0), new_section)
    with open(file_path, 'w') as f:
        f.write(content)
    print("Patched successfully")
else:
    print("Could not find section to patch")
