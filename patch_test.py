import re

file_path = 'test/widget_test.dart'
with open(file_path, 'r') as f:
    content = f.read()

content = content.replace("expect(find.text('Número de Membresía'), findsOneWidget);", "expect(find.text('Membresía'), findsOneWidget);")
content = content.replace("find.widgetWithText(TextFormField, 'Número de Membresía')", "find.widgetWithText(TextFormField, 'Membresía')")
content = content.replace("expect(find.text('Número de Membresía'), findsNothing);", "expect(find.text('Membresía'), findsNothing);")

with open(file_path, 'w') as f:
    f.write(content)
