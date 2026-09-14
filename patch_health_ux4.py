file_path = 'lib/features/profile/views/health_view.dart'
with open(file_path, 'r') as f:
    content = f.read()

# Fix 1: Restore RefreshIndicator and remove Form
content = content.replace(
"""    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Form(
        key: _formKey,
        child: Column(""",
"""    final warningBgColor = isDark ? AppTheme.warningColor.withOpacity(0.1) : const Color(0xFFFFF8EA);
    final warningBorderColor = isDark ? AppTheme.warningColor.withOpacity(0.3) : const Color(0xFFFFE0A3);
    final warningIconColor = isDark ? AppTheme.warningColor : const Color(0xFFE6A23C);
    final warningTextColor = isDark ? AppTheme.warningColor : const Color(0xFFB88230);
    return RefreshIndicator(
      color: AppTheme.primaryColor,
      backgroundColor: Theme.of(context).colorScheme.surface,
      onRefresh: () async {
         _isInit = false;
         ref.invalidate(healthProvider);
      },
      child: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        physics: const AlwaysScrollableScrollPhysics(),"""
)

# Fix Column end matching ListView end
content = content.replace(
"""            ],
          ],
        ),
      ),
    );""",
"""            ],
          ],
      ),
    );"""
)

# Fix 2: _emergencyContactType -> _selectedContactId
content = content.replace("if (_emergencyContactType == 'externo') ...[", "if (_selectedContactId == 'externo') ...[")

# Fix 3: _saveHealthInfo
content = content.replace(
"""                  onPressed: () {
                    // Action handled by context or provider usually, leaving empty for UI purposes
                  },""",
"""                  onPressed: _saveHealthInfo,"""
)

with open(file_path, 'w') as f:
    f.write(content)
print("Fix applied")
