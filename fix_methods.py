import re

file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

# The methods start with "Widget _buildVitalsSection" and end before "// --- TAB: EXPEDIENTE HISTÓRICO ---"
# They were incorrectly placed at the END of the file or somewhere else.
match = re.search(r'(  Widget _buildVitalsSection\(VitalsData vitals, bool isDark\).*?)(?=  // --- TAB: EXPEDIENTE HISTÓRICO ---)', content, re.DOTALL)
if match:
    vitals_methods = match.group(1)
    content = content.replace(vitals_methods, '') # remove it from where it is
    
    # insert it right before the last closing brace of the state class, 
    # but the state class is "_HealthViewState". 
    # Let's just put it right before _buildMedicalRecordsTab which is inside the class.
    content = content.replace('  // --- TAB: EXPEDIENTE HISTÓRICO ---', vitals_methods + '\n  // --- TAB: EXPEDIENTE HISTÓRICO ---')
    
    with open(file_path, 'w') as f:
        f.write(content)
        print("Moved successfully")
else:
    print("Not found")

