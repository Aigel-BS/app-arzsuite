import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

replacement = """
                 Row(
                   children: [
                     Icon(Icons.medical_information_outlined, 
                         color: isDark ? Colors.white : AppTheme.neutral900, 
                         size: 20),
                     const SizedBox(width: 8),
                     Text('Datos Médicos', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                   ],
                 ),
                 const SizedBox(height: 16),
                 if (canEdit) ...[
                   _buildSensitiveField('Tipo de Sangre', canEdit, controller: _bloodTypeCtrl, icon: Icons.bloodtype_outlined),
                   const SizedBox(height: 16),
                   _buildSensitiveField('Alergias', canEdit, controller: _allergiesCtrl, icon: Icons.no_food_outlined),
                   const SizedBox(height: 16),
                   _buildSensitiveField('Padecimientos', canEdit, controller: _conditionsCtrl, icon: Icons.sick_outlined),
                   const SizedBox(height: 16),
                   _buildSensitiveField('Notas Médicas adicionales', canEdit, controller: _medicalNotesCtrl, icon: Icons.note_alt_outlined),
                 ] else ...[
                   Row(
                     children: [
                       Expanded(
                         child: _buildVitalCard(
                           'Tipo de Sangre',
                           _bloodTypeCtrl.text.isNotEmpty ? _bloodTypeCtrl.text : '--',
                           '',
                           Icons.bloodtype_outlined,
                           const Color(0xFFFFEBEE),
                           const Color(0xFFD32F2F),
                         ),
                       ),
                       const SizedBox(width: 12),
                       Expanded(
                         child: _buildVitalCard(
                           'Alergias',
                           _allergiesCtrl.text.isNotEmpty ? _allergiesCtrl.text : '--',
                           '',
                           Icons.no_food_outlined,
                           const Color(0xFFFFF3E0),
                           const Color(0xFFE65100),
                         ),
                       ),
                     ],
                   ),
                   const SizedBox(height: 12),
                   Row(
                     children: [
                       Expanded(
                         child: _buildVitalCard(
                           'Padecimientos',
                           _conditionsCtrl.text.isNotEmpty ? _conditionsCtrl.text : '--',
                           '',
                           Icons.sick_outlined,
                           const Color(0xFFE4F0FB),
                           const Color(0xFF1E88E5),
                         ),
                       ),
                       const SizedBox(width: 12),
                       Expanded(
                         child: _buildVitalCard(
                           'Notas Médicas',
                           _medicalNotesCtrl.text.isNotEmpty ? _medicalNotesCtrl.text : '--',
                           '',
                           Icons.note_alt_outlined,
                           const Color(0xFFE8F5E9),
                           const Color(0xFF2E7D32),
                         ),
                       ),
                     ],
                   ),
                 ],
"""

old_section = re.search(r"Row\(\s*children:\s*\[\s*Icon\(Icons\.medical_information_outlined.*?(?=\s*\]\,\s*\)\,\s*const SizedBox\(height: 24\)\,)", content, re.DOTALL)
if old_section:
    content = content.replace(old_section.group(0), replacement.strip())
    with open(file_path, 'w') as f:
        f.write(content)
    print("Patched successfully")
else:
    print("Failed to find section")
