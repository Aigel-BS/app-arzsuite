import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

content = content.replace("AppTheme.darkCardColor", "const Color(0xFF1E1E1E)")
content = content.replace("AppTheme.darkBorderColor", "const Color(0xFF333333)")

with open(file_path, 'w') as f:
    f.write(content)
