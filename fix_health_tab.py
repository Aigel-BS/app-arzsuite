import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

start_tag = "Widget _buildHealthInfoTab(HealthInfo? info, bool canEdit, List<FamilyMember> familyMembers, VitalsData? vitals) {"
end_tag = "Widget _buildImportantWidgets"

start_idx = content.find(start_tag)
end_idx = content.find(end_tag)

if start_idx == -1 or end_idx == -1:
    print("Could not find boundaries")
    exit(1)

new_tab = """Widget _buildHealthInfoTab(HealthInfo? info, bool canEdit, List<FamilyMember> familyMembers, VitalsData? vitals) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final warningBgColor = isDark ? AppTheme.warningColor.withOpacity(0.1) : const Color(0xFFFFF8EA);
    final warningBorderColor = isDark ? AppTheme.warningColor.withOpacity(0.3) : const Color(0xFFFFE0A3);
    final warningIconColor = isDark ? AppTheme.warningColor : const Color(0xFFE6A23C);
    final warningTextColor = isDark ? AppTheme.warningColor : const Color(0xFFB88230);
    
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      backgroundColor: Theme.of(context).colorScheme.surface,
      onRefresh: () async {
         _isInit = false;
         ref.invalidate(healthProvider);
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ALERT
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: warningBgColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: warningBorderColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: warningIconColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tu información está protegida. Si deseas actualizarla, contacta a la administración para autorizar tu edición.',
                      style: TextStyle(color: warningTextColor, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // IMPORTANT WIDGETS
            _buildImportantWidgets(info, vitals, canEdit),

            const SizedBox(height: 24),

            // ADDITIONAL DETAILS
            _buildAdditionalDetailsList(info, vitals, canEdit),

            const SizedBox(height: 24),
            
            // EMERGENCY CONTACT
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
                  if (_selectedContactId == 'externo') ...[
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
                  onPressed: _saveHealthInfo,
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

  """

content = content[:start_idx] + new_tab + content[end_idx:]

with open(file_path, 'w') as f:
    f.write(content)
print("Fix applied")
