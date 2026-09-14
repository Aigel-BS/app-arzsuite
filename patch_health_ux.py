import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

# I will replace from `Widget _buildHealthInfoTab` down to the end of `_buildVitalsSection` to completely revamp the UI.
# Let's find the start of `Widget _buildHealthInfoTab`
start_idx = content.find("Widget _buildHealthInfoTab(HealthInfo? info, bool canEdit, List<FamilyMember> familyMembers, VitalsData? vitals) {")
if start_idx == -1:
    print("Could not find start")
    exit(1)

# Find the end of `_buildVitalsSection`
end_idx = content.find("Widget _buildFamilySection", start_idx)
if end_idx == -1:
    print("Could not find end")
    exit(1)

old_code = content[start_idx:end_idx]

new_code = """Widget _buildHealthInfoTab(HealthInfo? info, bool canEdit, List<FamilyMember> familyMembers, VitalsData? vitals) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ALERT
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF9E6),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFFE082)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, color: Color(0xFFF57F17)),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tu información está protegida. Si deseas actualizarla, contacta a la administración para autorizar tu edición.',
                      style: TextStyle(color: Color(0xFFE65100), fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // DATOS MÉDICOS Y VITALES IMPORTANTES (Widgets)
            _buildImportantWidgets(info, vitals, canEdit),

            const SizedBox(height: 24),

            // DETALLES ADICIONALES (Listado)
            _buildAdditionalDetailsList(info, vitals, canEdit),

            const SizedBox(height: 24),
            
            // CONTACTO DE EMERGENCIA
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.neutral200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.contact_emergency_outlined, color: Color(0xFFB79A46), size: 20),
                      SizedBox(width: 8),
                      Text('Contacto de Emergencia', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildContactTypeDropdown(canEdit, familyMembers),
                  if (_emergencyContactType == 'externo') ...[
                    const SizedBox(height: 16),
                    _buildSensitiveField('Nombre del Contacto Externo', canEdit, controller: _emergencyNameCtrl, icon: Icons.person_outline),
                  ],
                  const SizedBox(height: 16),
                  _buildSensitiveField('Teléfono de Emergencia', canEdit, controller: _emergencyPhoneCtrl, icon: Icons.phone_outlined, isPhone: true),
                ],
              ),
            ),
            
            if (canEdit) ...[
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    // Update action handled outside this view normally, but we keep it here just in case
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB79A46),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Guardar Cambios', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildImportantWidgets(HealthInfo? info, VitalsData? vitals, bool canEdit) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? const Color(0xFF333333) : AppTheme.neutral200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.health_and_safety_outlined, color: isDark ? Colors.white : AppTheme.neutral900, size: 20),
                  const SizedBox(width: 8),
                  Text('Información Vital', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : AppTheme.neutral900)),
                ],
              ),
              Text('Última visita: ${vitals?.date ?? '--'}', style: const TextStyle(fontSize: 12, color: AppTheme.neutral500)),
            ],
          ),
          const SizedBox(height: 20),
          
          if (canEdit) ...[
            _buildSensitiveField('Tipo de Sangre', canEdit, controller: _bloodTypeCtrl, icon: Icons.bloodtype_outlined),
            const SizedBox(height: 16),
            _buildSensitiveField('Alergias', canEdit, controller: _allergiesCtrl, icon: Icons.no_food_outlined),
            const SizedBox(height: 20),
          ],
          
          // Row 1: Tipo de Sangre & Alergias (if not editing)
          if (!canEdit) ...[
            Row(
              children: [
                Expanded(child: _buildVitalCard('Tipo de Sangre', _bloodTypeCtrl.text.isNotEmpty ? _bloodTypeCtrl.text : '--', '', Icons.bloodtype_rounded, const Color(0xFFFFEBEE), const Color(0xFFD32F2F))),
                const SizedBox(width: 12),
                Expanded(child: _buildVitalCard('Alergias', _allergiesCtrl.text.isNotEmpty ? _allergiesCtrl.text : '--', '', Icons.no_food_rounded, const Color(0xFFFFF3E0), const Color(0xFFE65100))),
              ],
            ),
            const SizedBox(height: 12),
          ],
          
          // Row 2: Tensión Arterial & Glucosa
          Row(
            children: [
              Expanded(child: _buildVitalCard('Tensión Arterial', vitals?.tensionArterial != null ? vitals!.tensionArterial! : '--', 'mmHg', Icons.monitor_heart_rounded, const Color(0xFFE4F0FB), const Color(0xFF1E88E5))),
              const SizedBox(width: 12),
              Expanded(child: _buildVitalCard('Glucosa', vitals?.glucosa != null ? '${vitals!.glucosa}' : '--', 'mg/dL', Icons.science_rounded, const Color(0xFFF1F8E9), const Color(0xFF558B2F))),
            ],
          ),
          const SizedBox(height: 12),
          
          // Row 3: Frec. Cardíaca & Saturación
          Row(
            children: [
              Expanded(child: _buildVitalCard('Frec. Cardíaca', vitals?.frecuenciaCardiaca != null ? '${vitals!.frecuenciaCardiaca}' : '--', 'lpm', Icons.favorite_rounded, const Color(0xFFFCE4EC), const Color(0xFFC2185B))),
              const SizedBox(width: 12),
              Expanded(child: _buildVitalCard('Saturación O2', vitals?.saturacionOxigeno != null ? '${vitals!.saturacionOxigeno}' : '--', '%', Icons.air_rounded, const Color(0xFFE0F7FA), const Color(0xFF006064))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalDetailsList(HealthInfo? info, VitalsData? vitals, bool canEdit) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? const Color(0xFF333333) : AppTheme.neutral200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.list_alt_rounded, color: isDark ? Colors.white : AppTheme.neutral900, size: 20),
              const SizedBox(width: 8),
              Text('Detalles Adicionales', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : AppTheme.neutral900)),
            ],
          ),
          const SizedBox(height: 20),
          
          if (canEdit) ...[
            _buildSensitiveField('Padecimientos', canEdit, controller: _conditionsCtrl, icon: Icons.sick_outlined),
            const SizedBox(height: 16),
            _buildSensitiveField('Notas Médicas adicionales', canEdit, controller: _medicalNotesCtrl, icon: Icons.note_alt_outlined),
          ] else ...[
            _buildListDetailItem('Padecimientos', _conditionsCtrl.text.isNotEmpty ? _conditionsCtrl.text : 'Ninguno registrado', Icons.sick_outlined, isDark),
            const Divider(height: 24, thickness: 1),
            _buildListDetailItem('Notas Médicas', _medicalNotesCtrl.text.isNotEmpty ? _medicalNotesCtrl.text : 'Sin notas adicionales', Icons.note_alt_outlined, isDark),
          ],
          
          const Divider(height: 24, thickness: 1),
          _buildListDetailItem('Temperatura', vitals?.temperatura != null ? '${vitals!.temperatura} °C' : '--', Icons.thermostat_outlined, isDark),
          const Divider(height: 24, thickness: 1),
          _buildListDetailItem('Frecuencia Respiratoria', vitals?.frecuenciaRespiratoria != null ? '${vitals!.frecuenciaRespiratoria} RPM' : '--', Icons.water_drop_outlined, isDark),
          const Divider(height: 24, thickness: 1),
          Row(
            children: [
              Expanded(child: _buildListDetailItem('Peso', vitals?.peso != null ? '${vitals!.peso} kg' : '--', Icons.monitor_weight_outlined, isDark)),
              Container(width: 1, height: 40, color: isDark ? Colors.white24 : AppTheme.neutral200),
              const SizedBox(width: 16),
              Expanded(child: _buildListDetailItem('Altura', vitals?.altura != null ? '${vitals!.altura} m' : '--', Icons.height_outlined, isDark)),
            ],
          ),
          const Divider(height: 24, thickness: 1),
          _buildListDetailItem('IMC (Índice de Masa Corporal)', vitals?.imc != null ? '${vitals!.imc}' : '--', Icons.accessibility_new_outlined, isDark),
        ],
      ),
    );
  }

  Widget _buildListDetailItem(String title, String value, IconData icon, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: isDark ? Colors.white70 : AppTheme.neutral500),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : AppTheme.neutral500, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(fontSize: 15, color: isDark ? Colors.white : AppTheme.neutral900, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  """

content = content.replace(old_code, new_code)
with open(file_path, 'w') as f:
    f.write(content)
print("UX refactor applied successfully")
