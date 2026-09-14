file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

content = content.replace("if (vitals?.date != null)\n                Text('Última visita: ${vitals!.date!}', \n                    style: const TextStyle(fontSize: 12, color: AppTheme.neutral500)),", "Text('Última visita: ${vitals?.date ?? '--'}', \n                    style: const TextStyle(fontSize: 12, color: AppTheme.neutral500)),")

with open(file_path, 'w') as f:
    f.write(content)
