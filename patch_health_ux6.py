import re
file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

# Fix isDark missing
is_dark_pattern = re.compile(r"(Widget _buildHealthInfoTab\(.*?\) \{)(\s*final warningBgColor)", re.DOTALL)
content = is_dark_pattern.sub(r"\1\n    final isDark = Theme.of(context).brightness == Brightness.dark;\n\2", content)

# Fix ListView back to SingleChildScrollView with Column
listview_pattern = re.compile(r"child:\s*ListView\(\s*padding:\s*const EdgeInsets\.symmetric\(horizontal: 16, vertical: 24\),\s*physics:\s*const AlwaysScrollableScrollPhysics\(\),\s*crossAxisAlignment:\s*CrossAxisAlignment\.start,\s*children:\s*\[", re.DOTALL)
content = listview_pattern.sub(r"child: SingleChildScrollView(\n        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),\n        physics: const AlwaysScrollableScrollPhysics(),\n        child: Column(\n          crossAxisAlignment: CrossAxisAlignment.start,\n          children: [", content)


# Fix the ending tags. Let's find the end of _buildHealthInfoTab. 
# Right now it's:
#            ],
#          ],
#        ),
#      ),
#    );
#  }
# Which is actually correct because I want child: SingleChildScrollView( ... child: Column( ... ) )
# Wait, currently the file has:
#            ],
#          ],
#        ),
#      ),
#    );
#  }
# Let's check how many closing parens are there.
# return RefreshIndicator( ... child: ListView( ... ) );
# But right now it is:
# return RefreshIndicator( ... child: ListView( ... children: [ ... ] ] ), ), );
# Let's just fix it by replacing the whole method end.
