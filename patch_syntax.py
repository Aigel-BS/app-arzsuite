file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

content = content.replace("                 ],\n             ),\n           ),", "                 ],\n               ],\n             ),\n           ),")

with open(file_path, 'w') as f:
    f.write(content)
