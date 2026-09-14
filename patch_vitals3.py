import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

# Replace all occurrences of the block, then only insert it once
content = content.replace("           const SizedBox(height: 24),\n\n           if (vitals != null) _buildVitalsSection(vitals, isDark),\n           \n           Container(", "           const SizedBox(height: 24),\n           \n           Container(")

content = content.replace("           const SizedBox(height: 24),\n           \n           Container(", "           const SizedBox(height: 24),\n\n           if (vitals != null) _buildVitalsSection(vitals, isDark),\n           \n           Container(", 1)

with open(file_path, 'w') as f:
    f.write(content)
