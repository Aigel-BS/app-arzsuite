import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

replacement = """           const SizedBox(height: 24),

           if (vitals != null) _buildVitalsSection(vitals, isDark),
           
           Container("""

content = content.replace("           const SizedBox(height: 24),\n           \n           Container(", replacement)

with open(file_path, 'w') as f:
    f.write(content)
