import re

file_path = 'test/widget_test.dart'
with open(file_path, 'r') as f:
    content = f.read()

content = content.replace("expect(find.text('Verificar e Iniciar Sesión'), findsOneWidget);", "expect(find.text('Iniciar Sesión'), findsOneWidget);")

with open(file_path, 'w') as f:
    f.write(content)
