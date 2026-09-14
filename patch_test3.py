import re

file_path = 'test/widget_test.dart'
with open(file_path, 'r') as f:
    content = f.read()

content = content.replace("expect(find.text('123456'), findsOneWidget);", "expect(find.text('123456'), findsOneWidget);\n    await tester.pump(const Duration(seconds: 5));")

with open(file_path, 'w') as f:
    f.write(content)
