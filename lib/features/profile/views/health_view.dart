import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/widgets/toast_alerts.dart';
import 'package:flutter/services.dart';
import '../../../core/widgets/custom_premium_app_bar.dart';

// ----- Validators & Formatters -----
class PhoneInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    String text = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (text.length > 10) text = text.substring(0, 10);
    
    String result = '';
    for (int i = 0; i < text.length; i++) {
      if (i == 2 || i == 6) result += '-';
      result += text[i];
    }
    
    // Attempt cursor preservation logic if typing at end, else clamp
    int selectionIndex = newValue.selection.end;
    if (selectionIndex >= newValue.text.length) {
      selectionIndex = result.length;
    } else {
      // Basic approximation for UX
      selectionIndex = result.length;
    }

    return TextEditingValue(
      text: result,
      selection: TextSelection.collapsed(offset: selectionIndex),
    );
  }
}

// ----- Models -----
class HealthInfo {
  final String? bloodType;
  final String? allergies;
  final String? conditions;
  final String? activeMedications;
  final String? familyHistory;
  final String? surgicalHistory;
  final String? medicalNotes;
  final String? emergencySocioId;
  final String? emergencyContactName;
  final String? emergencyContactPhone;

  HealthInfo({
    this.bloodType,
    this.allergies,
    this.conditions,
    this.activeMedications,
    this.familyHistory,
    this.surgicalHistory,
    this.medicalNotes,
    this.emergencySocioId,
    this.emergencyContactName,
    this.emergencyContactPhone,
  });

  factory HealthInfo.fromJson(Map<String, dynamic> json) {
    return HealthInfo(
      bloodType: json['blood_type'] as String?,
      allergies: json['allergies'] as String?,
      conditions: (json['chronic_conditions'] ?? json['conditions']) as String?,
      activeMedications: json['active_medications'] as String?,
      familyHistory: json['family_history'] as String?,
      surgicalHistory: json['surgical_history'] as String?,
      medicalNotes: (json['general_notes'] ?? json['medical_notes']) as String?,
      emergencySocioId: json['emergency_socio_id']?.toString(),
      emergencyContactName: json['emergency_contact_name'] as String?,
      emergencyContactPhone: json['emergency_contact_phone'] as String?,
    );
  }
}

class MedicalRecord {
  final int id;
  final String? patientName;
  final String? visitDate;
  final String? locationName;
  final String? medicalPersonnel;
  final String? visitReason;
  final String? diagnosis;
  final String? treatmentPlan;
  final String? padecimientoActual;
  final String? exploracionFisica;
  final String? notasEnfermeria;
  final Map<String, dynamic>? vitals;
  final List<dynamic>? materiales;

  MedicalRecord({
    required this.id,
    this.patientName,
    this.visitDate,
    this.locationName,
    this.medicalPersonnel,
    this.visitReason,
    this.diagnosis,
    this.treatmentPlan,
    this.padecimientoActual,
    this.exploracionFisica,
    this.notasEnfermeria,
    this.vitals,
    this.materiales,
  });

  factory MedicalRecord.fromJson(Map<String, dynamic> json) {
    return MedicalRecord(
      id: json['id'],
      patientName: json['patient_name'],
      visitDate: json['visit_date'],
      locationName: json['location_name'],
      medicalPersonnel: json['medical_personnel'],
      visitReason: json['visit_reason'],
      diagnosis: json['diagnosis'],
      treatmentPlan: json['treatment_plan'],
      padecimientoActual: json['padecimiento_actual'],
      exploracionFisica: json['exploracion_fisica'],
      notasEnfermeria: json['notas_enfermeria'],
      vitals: json['vitals'] as Map<String, dynamic>?,
      materiales: json['materiales'] as List<dynamic>?,
    );
  }
}

class FamilyMember {
  final int id;
  final String name;
  final int? age;
  final String? phone;
  final String? relationship;

  FamilyMember({
    required this.id,
    required this.name,
    this.age,
    this.phone,
    this.relationship,
  });

  factory FamilyMember.fromJson(Map<String, dynamic> json) {
    return FamilyMember(
      id: json['id'],
      name: json['name'],
      age: json['age'],
      phone: json['phone'],
      relationship: json['relationship'],
    );
  }
}


class VitalsData {
  final String? date;
  final dynamic temperatura;
  final dynamic saturacionOxigeno;
  final dynamic frecuenciaRespiratoria;
  final dynamic glucosa;
  final String? tensionArterial;
  final dynamic frecuenciaCardiaca;
  final dynamic peso;
  final dynamic altura;
  final dynamic imc;

  VitalsData({
    this.date,
    this.temperatura,
    this.saturacionOxigeno,
    this.frecuenciaRespiratoria,
    this.glucosa,
    this.tensionArterial,
    this.frecuenciaCardiaca,
    this.peso,
    this.altura,
    this.imc,
  });

  factory VitalsData.fromJson(Map<String, dynamic> json) {
    return VitalsData(
      date: json['date']?.toString(),
      temperatura: json['temperatura'],
      saturacionOxigeno: json['saturacion_oxigeno'],
      frecuenciaRespiratoria: json['frecuencia_respiratoria'],
      glucosa: json['glucosa'],
      tensionArterial: json['tension_arterial']?.toString(),
      frecuenciaCardiaca: json['frecuencia_cardiaca'],
      peso: json['peso'],
      altura: json['altura'],
      imc: json['imc'],
    );
  }
}

class HealthData {
  final VitalsData? vitals;
  final List<VitalsData> vitalsHistory;
  final HealthInfo? healthInfo;
  final List<MedicalRecord> medicalRecords;
  final List<FamilyMember> familyMembers;
  final bool canEditMedicalData;

  HealthData({
    this.healthInfo, 
    required this.medicalRecords, 
    required this.familyMembers,
    this.canEditMedicalData = false,
    this.vitals,
    this.vitalsHistory = const [],
  });

  factory HealthData.fromJson(Map<String, dynamic> json) {
    return HealthData(
      healthInfo: json['health_info'] != null ? HealthInfo.fromJson(json['health_info']) : null,
      canEditMedicalData: json['can_edit_medical_data'] == true,
      vitals: json['vitals'] != null ? VitalsData.fromJson(json['vitals']) : null,
      vitalsHistory: (json['vitals_history'] as List?)?.map((e) => VitalsData.fromJson(e)).toList() ?? [],
      medicalRecords: (json['medical_records'] as List?)
              ?.map((e) => MedicalRecord.fromJson(e))
              .toList() ??
          [],
      familyMembers: (json['family_members'] as List?)
              ?.map((e) => FamilyMember.fromJson(e))
              .toList() ??
          [],
    );
  }
}

// ----- Provider -----
final healthProvider = FutureProvider.autoDispose<HealthData>((ref) async {
  final apiClient = ref.watch(apiClientNotifierProvider);
  if (apiClient.token == null || apiClient.token!.isEmpty) {
    return HealthData(medicalRecords: [], familyMembers: []);
  }

  final response = await apiClient.dio.get(
    'arzsuite/health',
    queryParameters: {'_t': DateTime.now().millisecondsSinceEpoch},
  );
  
  var responseData = response.data;
  if (responseData is String) {
    responseData = jsonDecode(responseData);
  }
  
  if (response.statusCode == 200 && responseData['success'] == true) {
    return HealthData.fromJson(responseData['data']);
  } else {
    throw Exception(responseData['message'] ?? 'Error al obtener información de salud');
  }
});

// ----- View -----
class HealthView extends ConsumerStatefulWidget {
  const HealthView({super.key});

  @override
  ConsumerState<HealthView> createState() => _HealthViewState();
}

class _HealthViewState extends ConsumerState<HealthView> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  
  bool _isInit = false;
  
  // Info Médica Controllers
  final _bloodTypeCtrl = TextEditingController();
  final _allergiesCtrl = TextEditingController();
  final _conditionsCtrl = TextEditingController();
  final _activeMedicationsCtrl = TextEditingController();
  final _familyHistoryCtrl = TextEditingController();
  final _surgicalHistoryCtrl = TextEditingController();
  final _medicalNotesCtrl = TextEditingController();
  final _emergencyNameCtrl = TextEditingController();
  final _emergencyPhoneCtrl = TextEditingController();

  // Expediente Controller
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  DateTime? _selectedDateFilter;
  
  String? _selectedContactId;
  
  // Charts Controller
  String _chartFilter = '5';
  DateTime? _chartStartDate;
  DateTime? _chartEndDate;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _bloodTypeCtrl.dispose();
    _allergiesCtrl.dispose();
    _conditionsCtrl.dispose();
    _medicalNotesCtrl.dispose();
    _emergencyNameCtrl.dispose();
    _emergencyPhoneCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _initControllers(HealthInfo? info, List<FamilyMember> familyMembers) {
    if (_isInit) return;
    if (info != null) {
       _bloodTypeCtrl.text = info.bloodType ?? '';
       _allergiesCtrl.text = info.allergies ?? '';
       _conditionsCtrl.text = info.conditions ?? '';
       _activeMedicationsCtrl.text = info.activeMedications ?? '';
       _familyHistoryCtrl.text = info.familyHistory ?? '';
       _surgicalHistoryCtrl.text = info.surgicalHistory ?? '';
       _medicalNotesCtrl.text = info.medicalNotes ?? '';
       
       final eName = info.emergencyContactName ?? '';
       _emergencyNameCtrl.text = eName;
       
       String phone = info.emergencyContactPhone ?? '';
       phone = phone.replaceAll(RegExp(r'\D'), '');
       if (phone.length > 10) phone = phone.substring(0, 10);
       String formattedPhone = '';
       for (int i = 0; i < phone.length; i++) {
         if (i == 2 || i == 6) formattedPhone += '-';
         formattedPhone += phone[i];
       }
       _emergencyPhoneCtrl.text = formattedPhone;
       
       if (info.emergencySocioId != null && info.emergencySocioId!.isNotEmpty) {
           _selectedContactId = info.emergencySocioId;
       } else if (eName.isNotEmpty) {
           // Find in family by exact name match
           final match = familyMembers.where((m) => m.name == eName).firstOrNull;
           if (match != null) {
               _selectedContactId = match.id.toString();
           } else {
               _selectedContactId = 'externo';
           }
       } else {
           _selectedContactId = null;
       }
    }
    _isInit = true;
  }

  Future<void> _saveHealthInfo() async {
    try {
       final apiClient = ref.read(apiClientNotifierProvider);
       if (apiClient == null) throw Exception('API no disponible');
       
       if (_selectedContactId == null && (_emergencyNameCtrl.text.isNotEmpty || _emergencyPhoneCtrl.text.isNotEmpty)) {
          ToastAlerts.showError(context, 'Por favor, selecciona un tipo de contacto de emergencia');
          return;
       }

       final data = {
          'blood_type': _bloodTypeCtrl.text.trim(),
          'allergies': _allergiesCtrl.text.trim(),
          'conditions': _conditionsCtrl.text.trim(),
          'active_medications': _activeMedicationsCtrl.text.trim(),
          'family_history': _familyHistoryCtrl.text.trim(),
          'surgical_history': _surgicalHistoryCtrl.text.trim(),
          'medical_notes': _medicalNotesCtrl.text.trim(),
          'emergency_socio_id': _selectedContactId == 'externo' ? null : _selectedContactId,
          'emergency_contact_name': _emergencyNameCtrl.text.trim(),
          'emergency_contact_phone': _emergencyPhoneCtrl.text.replaceAll(RegExp(r'\D'), ''),
       };
       
       final res = await apiClient.dio.post('arzsuite/health/update', data: data);
       
       if (res.statusCode == 200 || res.statusCode == 201) {
          if (!mounted) return;
          _isInit = false;
          ref.invalidate(healthProvider);
          ToastAlerts.showSuccess(context, 'Información guardada correctamente');
       } else {
          throw Exception('Error al guardar');
       }
    } catch (e) {
       if (!mounted) return;
       ToastAlerts.showError(context, 'No se pudo guardar. Verifica tus permisos o conexión.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final healthAsyncValue = ref.watch(healthProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      appBar: const CustomPremiumAppBar(
        title: 'Salud y Expediente',
        subtitle: 'Tu información médica',
        icon: Icons.medical_information_outlined,
      ),
      body: healthAsyncValue.when(
        data: (data) {
          if (!healthAsyncValue.isLoading && !healthAsyncValue.isRefreshing) {
            _initControllers(data.healthInfo, data.familyMembers);
          }

          return Column(
            children: [
              Container(
                height: 42,
                margin: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white.withOpacity(0.05) : const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(30),
                  border: isDark ? Border.all(color: Colors.white.withOpacity(0.1)) : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: TabBar(
                        controller: _tabController,
                        dividerColor: Colors.transparent,
                        indicatorSize: TabBarIndicatorSize.tab,
                        splashBorderRadius: BorderRadius.circular(30),
                        indicator: BoxDecoration(
                          color: isDark ? Colors.white.withOpacity(0.15) : Colors.white,
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: isDark ? [] : [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        labelColor: isDark ? Colors.white : AppTheme.primaryColor,
                        unselectedLabelColor: AppTheme.neutral500,
                        labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13),
                        labelPadding: EdgeInsets.zero,
                        tabs: const [
                          Tab(child: Align(alignment: Alignment.center, child: Text('Info Médica'))),
                          Tab(child: Align(alignment: Alignment.center, child: Text('Expediente'))),
                          Tab(child: Align(alignment: Alignment.center, child: Text('Gráficos'))),
                        ],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? AppTheme.primaryColor.withOpacity(0.2) : AppTheme.primaryColor.withOpacity(0.15),
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        onPressed: () {
                          _isInit = false;
                          ref.invalidate(healthProvider);
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        color: AppTheme.primaryColor,
                        constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                        padding: EdgeInsets.zero,
                        tooltip: 'Verificar permisos y refrescar',
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildHealthInfoTab(data.healthInfo, data.canEditMedicalData, data.familyMembers, data.vitals),
                    _buildMedicalRecordsTab(data.medicalRecords),
                    _buildChartsTab(data.vitalsHistory),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primaryColor)),
        error: (err, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 48, color: AppTheme.dangerColor),
                const SizedBox(height: 16),
                const Text('Ocurrió un error', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(err.toString(), textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.neutral500)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // --- TAB: INFO MÉDICA ---
  Widget _buildHealthInfoTab(HealthInfo? info, bool canEdit, List<FamilyMember> familyMembers, VitalsData? vitals) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final warningBgColor = isDark ? AppTheme.warningColor.withOpacity(0.1) : const Color(0xFFFFF8EA);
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
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ALERT
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: warningBgColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: warningBorderColor),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: warningIconColor),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Tu información está protegida. Si deseas actualizarla, contacta a la administración para autorizar tu edición.',
                      style: TextStyle(color: warningTextColor, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // IMPORTANT WIDGETS
            _buildImportantWidgets(info, vitals, canEdit),

            const SizedBox(height: 24),

            // ADDITIONAL DETAILS
            _buildAdditionalDetailsList(info, vitals, canEdit),

            const SizedBox(height: 24),
            
            // EMERGENCY CONTACT
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.neutral200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.contact_emergency_outlined, color: Color(0xFFB79A46), size: 20),
                      SizedBox(width: 8),
                      Text('Contacto de Emergencia', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _buildContactTypeDropdown(canEdit, familyMembers),
                  if (_selectedContactId == 'externo') ...[
                    const SizedBox(height: 16),
                    _buildSensitiveField('Nombre del Contacto Externo', canEdit, controller: _emergencyNameCtrl, icon: Icons.person_outline),
                  ],
                  const SizedBox(height: 16),
                  _buildSensitiveField('Teléfono de Emergencia', canEdit, controller: _emergencyPhoneCtrl, icon: Icons.phone_outlined, isPhone: true),
                ],
              ),
            ),
            
            if (canEdit) ...[
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _saveHealthInfo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFB79A46),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: const Text('Guardar Cambios', style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
            const SizedBox(height: 120),
          ],
        ),
      ),
    );
  }

  Widget _buildImportantWidgets(HealthInfo? info, VitalsData? vitals, bool canEdit) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? const Color(0xFF333333) : AppTheme.neutral200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.health_and_safety_outlined, color: isDark ? Colors.white : AppTheme.neutral900, size: 20),
                  const SizedBox(width: 8),
                  Text('Información Vital', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : AppTheme.neutral900)),
                ],
              ),
              Text('Última visita: ${vitals?.date ?? '--'}', style: const TextStyle(fontSize: 12, color: AppTheme.neutral500)),
            ],
          ),
          const SizedBox(height: 20),
          
          if (canEdit) ...[
            _buildSensitiveField('Tipo de Sangre', canEdit, controller: _bloodTypeCtrl, icon: Icons.bloodtype_outlined),
            const SizedBox(height: 20),
          ],
          
          if (!canEdit) ...[
            Row(
              children: [
                Expanded(child: _buildVitalCard('Tipo de Sangre', _bloodTypeCtrl.text.isNotEmpty ? _bloodTypeCtrl.text : '--', '', Icons.bloodtype_rounded, const Color(0xFFFFEBEE), const Color(0xFFD32F2F))),
                const SizedBox(width: 12),
                Expanded(child: _buildVitalCard('Frec. Respiratoria', vitals?.frecuenciaRespiratoria != null ? '${vitals!.frecuenciaRespiratoria}' : '--', 'rpm', Icons.air_rounded, const Color(0xFFE8F5E9), const Color(0xFF2E7D32))),
              ],
            ),
            const SizedBox(height: 12),
          ],
          
          Row(
            children: [
              Expanded(child: _buildVitalCard('Tensión Arterial', vitals?.tensionArterial != null ? vitals!.tensionArterial! : '--', 'mmHg', Icons.monitor_heart_rounded, const Color(0xFFE4F0FB), const Color(0xFF1E88E5))),
              const SizedBox(width: 12),
              Expanded(child: _buildVitalCard('Glucosa', vitals?.glucosa != null ? '${vitals!.glucosa}' : '--', 'mg/dL', Icons.science_rounded, const Color(0xFFF1F8E9), const Color(0xFF558B2F))),
            ],
          ),
          const SizedBox(height: 12),
          
          Row(
            children: [
              Expanded(child: _buildVitalCard('Frec. Cardíaca', vitals?.frecuenciaCardiaca != null ? '${vitals!.frecuenciaCardiaca}' : '--', 'lpm', Icons.favorite_rounded, const Color(0xFFFCE4EC), const Color(0xFFC2185B))),
              const SizedBox(width: 12),
              Expanded(child: _buildVitalCard('Saturación O2', vitals?.saturacionOxigeno != null ? '${vitals!.saturacionOxigeno}' : '--', '%', Icons.air_rounded, const Color(0xFFE0F7FA), const Color(0xFF006064))),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalDetailsList(HealthInfo? info, VitalsData? vitals, bool canEdit) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? const Color(0xFF333333) : AppTheme.neutral200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.list_alt_rounded, color: isDark ? Colors.white : AppTheme.neutral900, size: 20),
              const SizedBox(width: 8),
              Text('Detalles Adicionales', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : AppTheme.neutral900)),
            ],
          ),
          const SizedBox(height: 20),
          
          if (canEdit) ...[
            _buildSensitiveField('Alergias', canEdit, controller: _allergiesCtrl, icon: Icons.no_food_outlined),
            const SizedBox(height: 16),
            _buildSensitiveField('Padecimientos crónicos', canEdit, controller: _conditionsCtrl, icon: Icons.sick_outlined),
            const SizedBox(height: 16),
            _buildSensitiveField('Medicamentos actuales', canEdit, controller: _activeMedicationsCtrl, icon: Icons.medication_outlined),
            const SizedBox(height: 16),
            _buildSensitiveField('Antecedentes familiares', canEdit, controller: _familyHistoryCtrl, icon: Icons.people_outline),
            const SizedBox(height: 16),
            _buildSensitiveField('Antecedentes quirúrgicos', canEdit, controller: _surgicalHistoryCtrl, icon: Icons.local_hospital_outlined),
            const SizedBox(height: 16),
            _buildSensitiveField('Notas Médicas generales', canEdit, controller: _medicalNotesCtrl, icon: Icons.note_alt_outlined),
          ] else ...[
            _buildListDetailItem('Alergias', _allergiesCtrl.text.isNotEmpty ? _allergiesCtrl.text : 'Sin alergias', Icons.no_food_outlined, isDark),
            const Divider(height: 24, thickness: 1),
            _buildListDetailItem('Padecimientos crónicos', _conditionsCtrl.text.isNotEmpty ? _conditionsCtrl.text : 'Ninguno registrado', Icons.sick_outlined, isDark),
            const Divider(height: 24, thickness: 1),
            _buildListDetailItem('Medicamentos actuales', _activeMedicationsCtrl.text.isNotEmpty ? _activeMedicationsCtrl.text : 'Ninguno registrado', Icons.medication_outlined, isDark),
            const Divider(height: 24, thickness: 1),
            _buildListDetailItem('Antecedentes familiares', _familyHistoryCtrl.text.isNotEmpty ? _familyHistoryCtrl.text : 'Ninguno registrado', Icons.people_outline, isDark),
            const Divider(height: 24, thickness: 1),
            _buildListDetailItem('Antecedentes quirúrgicos', _surgicalHistoryCtrl.text.isNotEmpty ? _surgicalHistoryCtrl.text : 'Ninguno registrado', Icons.local_hospital_outlined, isDark),
            const Divider(height: 24, thickness: 1),
            _buildListDetailItem('Notas Médicas generales', _medicalNotesCtrl.text.isNotEmpty ? _medicalNotesCtrl.text : 'Sin notas adicionales', Icons.note_alt_outlined, isDark),
            const Divider(height: 24, thickness: 1),
          ],
          
          Row(
            children: [
              Expanded(child: _buildListDetailItem('Peso', vitals?.peso != null ? '${vitals!.peso} kg' : '--', Icons.monitor_weight_outlined, isDark)),
              Container(width: 1, height: 40, color: isDark ? Colors.white24 : AppTheme.neutral200),
              const SizedBox(width: 16),
              Expanded(child: _buildListDetailItem('Altura', vitals?.altura != null ? '${vitals!.altura} m' : '--', Icons.height_outlined, isDark)),
            ],
          ),
          const Divider(height: 24, thickness: 1),
          _buildListDetailItem('IMC (Índice de Masa Corporal)', vitals?.imc != null ? '${vitals!.imc}' : '--', Icons.accessibility_new_outlined, isDark),
        ],
      ),
    );
  }

  Widget _buildListDetailItem(String title, String value, IconData icon, bool isDark) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: isDark ? Colors.white70 : AppTheme.neutral500),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 13, color: isDark ? Colors.white60 : AppTheme.neutral500, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(fontSize: 15, color: isDark ? Colors.white : AppTheme.neutral900, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
        ],
      ),
    );
  }

Widget _buildContactTypeDropdown(bool canEdit, List<FamilyMember> familyMembers) {
      final items = <DropdownMenuItem<String>>[];
      
      for (final member in familyMembers) {
          final isMinor = member.age != null && member.age! < 18;
          items.add(DropdownMenuItem(
              value: member.id.toString(),
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                          Icon(Icons.person, size: 20, color: isMinor ? AppTheme.neutral400 : AppTheme.neutral500),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                      Text(
                                          member.name,
                                          style: TextStyle(
                                              fontWeight: FontWeight.w500,
                                              fontSize: 14,
                                              color: isMinor ? AppTheme.neutral400 : null,
                                          ),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                      ),
                                      if (isMinor)
                                        Padding(
                                            padding: const EdgeInsets.only(top: 2),
                                            child: Text('${member.relationship ?? "Beneficiario"} (Menor de edad)', style: const TextStyle(fontSize: 11, color: AppTheme.dangerColor)),
                                        )
                                      else
                                        Padding(
                                            padding: const EdgeInsets.only(top: 2),
                                            child: Text(member.relationship ?? 'Beneficiario', style: const TextStyle(fontSize: 11, color: AppTheme.neutral400)),
                                        ),
                                  ],
                              ),
                          ),
                      ],
                  ),
              ),
          ));
      }
      
      items.add(const DropdownMenuItem(
          value: 'externo',
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                  children: [
                      Icon(Icons.person_add_alt_1, size: 20, color: AppTheme.primaryColor),
                      SizedBox(width: 10),
                      Text('Contacto Externo / Otro', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                  ],
              ),
          ),
      ));

      return DropdownButtonFormField<String>(
          value: _selectedContactId,
          decoration: InputDecoration(
            labelText: 'Seleccionar Beneficiario',
            labelStyle: const TextStyle(fontSize: 13),
            filled: true,
            fillColor: Theme.of(context).colorScheme.surface,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: AppTheme.neutral200.withOpacity(0.6)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
            ),
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          isExpanded: true,
          itemHeight: null,
          items: items,
          selectedItemBuilder: (BuildContext context) {
              return items.map((DropdownMenuItem<String> item) {
                  final String id = item.value!;
                  if (id == 'externo') {
                      return const Row(
                          children: [
                              Icon(Icons.person_add_alt_1, size: 20, color: AppTheme.primaryColor),
                              SizedBox(width: 10),
                              Expanded(child: Text('Contacto Externo / Otro', style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14), overflow: TextOverflow.ellipsis)),
                          ],
                      );
                  }
                  final match = familyMembers.where((m) => m.id.toString() == id).firstOrNull;
                  if (match == null) return const SizedBox.shrink();
                  
                  final isMinor = match.age != null && match.age! < 18;
                  return Row(
                      children: [
                          Icon(Icons.person, size: 20, color: isMinor ? AppTheme.neutral400 : AppTheme.neutral500),
                          const SizedBox(width: 10),
                          Expanded(
                              child: Text(
                                  match.name,
                                  style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      fontSize: 14,
                                      color: isMinor ? AppTheme.neutral400 : null,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                              ),
                          ),
                      ],
                  );
              }).toList();
          },
          onChanged: canEdit 
              ? (val) {
                  if (val == null) return;
                  
                  if (val != 'externo') {
                      final match = familyMembers.where((m) => m.id.toString() == val).firstOrNull;
                      if (match != null) {
                          if (match.age != null && match.age! < 18) {
                              ToastAlerts.showError(context, 'No puedes seleccionar a un beneficiario menor de 18 años como contacto de emergencia.');
                              // Do not update the state to the invalid selection
                              return;
                          }
                          _emergencyNameCtrl.text = match.name;
                          if (match.phone != null && match.phone!.isNotEmpty) {
                              String phone = match.phone!.replaceAll(RegExp(r'\D'), '');
                              if (phone.length > 10) phone = phone.substring(0, 10);
                              String formattedPhone = '';
                              for (int i = 0; i < phone.length; i++) {
                                  if (i == 2 || i == 6) formattedPhone += '-';
                                  formattedPhone += phone[i];
                              }
                              _emergencyPhoneCtrl.text = formattedPhone;
                          } else {
                              _emergencyPhoneCtrl.text = '';
                          }
                      }
                  } else {
                      _emergencyNameCtrl.text = '';
                      _emergencyPhoneCtrl.text = '';
                  }
                  
                  setState(() {
                      _selectedContactId = val;
                  });
              }
              : null,
      );
  }

  Widget _buildSensitiveField(String label, bool canEdit, {required TextEditingController controller, IconData? icon, bool isPhone = false}) {
    return TextFormField(
      controller: controller,
      readOnly: !canEdit,
      keyboardType: isPhone ? TextInputType.number : null,
      inputFormatters: isPhone ? [PhoneInputFormatter()] : null,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 13),
        prefixIcon: icon != null 
            ? Icon(icon, size: 20, color: AppTheme.neutral400)
            : null,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.neutral200.withOpacity(0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }


  Widget _buildVitalCard(String title, String value, String unit, IconData icon, Color bgColor, Color iconColor) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? iconColor.withOpacity(0.15) : bgColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: iconColor, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? AppTheme.neutral300 : AppTheme.neutral700,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : AppTheme.neutral900,
                ),
              ),
              const SizedBox(width: 4),
              Text(
                unit,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? AppTheme.neutral400 : AppTheme.neutral600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- TAB: EXPEDIENTE ---
  Widget _buildMedicalRecordsTab(List<MedicalRecord> records) {
    final filtered = records.where((r) {
       bool matchesText = true;
       if (_searchQuery.isNotEmpty) {
           final q = _searchQuery.toLowerCase();
           matchesText = (r.diagnosis?.toLowerCase().contains(q) ?? false) ||
                  (r.visitReason?.toLowerCase().contains(q) ?? false) ||
                  (r.medicalPersonnel?.toLowerCase().contains(q) ?? false) ||
                  (r.locationName?.toLowerCase().contains(q) ?? false) ||
                  (r.treatmentPlan?.toLowerCase().contains(q) ?? false);
       }

       bool matchesDate = true;
       if (_selectedDateFilter != null) {
           final dateStr = "${_selectedDateFilter!.year}-${_selectedDateFilter!.month.toString().padLeft(2, '0')}-${_selectedDateFilter!.day.toString().padLeft(2, '0')}";
           matchesDate = r.visitDate != null && r.visitDate!.startsWith(dateStr);
       }

       return matchesText && matchesDate;
    }).toList();

    // Limit to 5 if not searching, to avoid clutter
    final bool isSearching = _searchQuery.isNotEmpty || _selectedDateFilter != null;
    final toShow = !isSearching ? filtered.take(5).toList() : filtered;

    return Column(
      children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppTheme.spacingLarge, AppTheme.spacingLarge, AppTheme.spacingLarge, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchCtrl,
                    onChanged: (val) => setState(() => _searchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'Buscar diagnóstico, médico...',
                      hintStyle: const TextStyle(fontSize: 14),
                      prefixIcon: const Icon(Icons.search_rounded, color: AppTheme.primaryColor),
                      filled: true,
                      fillColor: Theme.of(context).colorScheme.surface,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppTheme.neutral200.withOpacity(0.5))),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide(color: AppTheme.neutral200.withOpacity(0.5))),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  height: 48,
                  width: 48,
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppTheme.neutral200.withOpacity(0.5)),
                  ),
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      _selectedDateFilter == null ? Icons.calendar_month_outlined : Icons.event_busy,
                      color: _selectedDateFilter == null ? AppTheme.primaryColor : AppTheme.dangerColor,
                    ),
                    tooltip: 'Filtrar por fecha',
                    onPressed: () async {
                      if (_selectedDateFilter != null) {
                        setState(() => _selectedDateFilter = null);
                        return;
                      }
                      final dt = await showDatePicker(
                        context: context,
                        initialDate: DateTime.now(),
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                        builder: (context, child) {
                          return Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: Theme.of(context).colorScheme.copyWith(
                                primary: AppTheme.primaryColor,
                              ),
                            ),
                            child: child!,
                          );
                        },
                      );
                      if (dt != null) {
                        setState(() => _selectedDateFilter = dt);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          if (_selectedDateFilter != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppTheme.spacingLarge),
              child: Align(
                alignment: Alignment.centerLeft,
                child: InputChip(
                  backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                  side: BorderSide.none,
                  label: Text(
                    'Fecha: ${_selectedDateFilter!.day.toString().padLeft(2, '0')}/${_selectedDateFilter!.month.toString().padLeft(2, '0')}/${_selectedDateFilter!.year}',
                    style: const TextStyle(color: AppTheme.primaryColor, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                  onDeleted: () => setState(() => _selectedDateFilter = null),
                  deleteIconColor: AppTheme.primaryColor,
                ),
              ),
            ),
         if (toShow.isEmpty)
           Expanded(
             child: Padding(
               padding: const EdgeInsets.all(AppTheme.spacingLarge),
               child: _buildEmptyState('No se encontraron visitas médicas.'),
             ),
           )
         else
           Expanded(
             child: ListView.builder(
               padding: const EdgeInsets.fromLTRB(AppTheme.spacingLarge, 8, AppTheme.spacingLarge, 120),
               itemCount: toShow.length + (!isSearching && filtered.length > 5 ? 1 : 0),
               itemBuilder: (context, index) {
                  if (index == toShow.length) {
                     return const Padding(
                       padding: EdgeInsets.all(16.0),
                       child: Center(
                         child: Text('Utiliza el buscador superior para encontrar más consultas.', style: TextStyle(color: AppTheme.neutral500, fontSize: 12), textAlign: TextAlign.center)
                       )
                     );
                  }
                  return _buildMedicalRecordCard(toShow[index]);
               },
             ),
           ),
      ],
    );
  }

  void _showMedicalRecordDetails(BuildContext context, MedicalRecord record) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
          ),
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 32,
            top: 12,
            left: 24,
            right: 24,
          ),
          child: DraggableScrollableSheet(
            initialChildSize: 0.7,
            minChildSize: 0.5,
            maxChildSize: 0.95,
            expand: false,
            builder: (_, controller) => ListView(
              controller: controller,
              children: [
                Center(
                  child: Container(
                    width: 48,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 28),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : AppTheme.neutral300,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Detalle de Consulta', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: isDark ? Colors.white : const Color(0xFF111827))),
                    InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : const Color(0xFFF3F4F6),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.close_rounded, size: 20, color: isDark ? Colors.white70 : const Color(0xFF4B5563)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),
                
                // Detailed info sections
                _buildDetailSection('Fecha y Ubicación', '${record.visitDate ?? 'Sin fecha'}${record.locationName != null ? ' • ${record.locationName}' : ''}', Icons.event_note_rounded, isDark),
                _buildDetailSection('Médico Atendió', 'Dr. ${record.medicalPersonnel ?? 'No asignado'}', Icons.medical_information_rounded, isDark),
                _buildDetailSection('Motivo de Consulta', record.visitReason, Icons.chat_bubble_outline_rounded, isDark),
                _buildDetailSection('Padecimiento Actual', record.padecimientoActual, Icons.sick_outlined, isDark),
                _buildDetailSection('Exploración Física', record.exploracionFisica, Icons.search_rounded, isDark),
                _buildDetailSection('Diagnóstico Principal', record.diagnosis, Icons.health_and_safety_rounded, isDark),
                _buildDetailSection('Plan de Tratamiento', record.treatmentPlan, Icons.healing_rounded, isDark),
                _buildDetailSection('Notas de Enfermería / Triage', record.notasEnfermeria, Icons.note_alt_outlined, isDark),
                
                if (record.vitals != null && record.vitals!.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 8, bottom: 16),
                    child: Text('Signos Vitales / Triage', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF111827))),
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: record.vitals!.entries.map((e) {
                      if (e.value == null || e.value.toString().trim().isEmpty) return const SizedBox.shrink();
                      String label = e.key.toUpperCase().replaceAll('_', ' ');
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white10 : const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE5E7EB)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: TextStyle(fontSize: 10, color: isDark ? Colors.white54 : const Color(0xFF6B7280), fontWeight: FontWeight.w600)),
                            const SizedBox(height: 2),
                            Text(e.value.toString(), style: TextStyle(fontSize: 14, color: isDark ? Colors.white : const Color(0xFF1F2937), fontWeight: FontWeight.bold)),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
                
                if (record.materiales != null && record.materiales!.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 16, bottom: 16),
                    child: Text('Insumos Consumidos', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isDark ? Colors.white : const Color(0xFF111827))),
                  ),
                  ...record.materiales!.map((m) {
                    final matName = m['material'] ?? 'Insumo';
                    final qty = m['cantidad'] ?? 1;
                    final obs = m['observaciones'] ?? '';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white10 : const Color(0xFFF9FAFB),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: isDark ? Colors.white12 : const Color(0xFFE5E7EB)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.medication_liquid_outlined, color: AppTheme.primaryColor, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('$matName', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: isDark ? Colors.white : const Color(0xFF1F2937))),
                                if (obs.toString().trim().isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(obs.toString(), style: TextStyle(fontSize: 12, color: isDark ? Colors.white70 : const Color(0xFF6B7280))),
                                ]
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('x$qty', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppTheme.primaryColor)),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ],
                
                const SizedBox(height: 32),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDetailSection(String title, String? content, IconData icon, bool isDark) {
    if (content == null || content.trim().isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 28.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.primaryColor.withOpacity(0.08),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: AppTheme.primaryColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyle(fontSize: 13, color: isDark ? Colors.white54 : const Color(0xFF6B7280), fontWeight: FontWeight.w600, letterSpacing: 0.3)),
                const SizedBox(height: 6),
                Text(content, style: TextStyle(fontSize: 16, color: isDark ? Colors.white : const Color(0xFF1F2937), height: 1.5, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMedicalRecordCard(MedicalRecord record) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    final mainTitle = (record.diagnosis != null && record.diagnosis!.isNotEmpty)
        ? record.diagnosis!
        : ((record.visitReason != null && record.visitReason!.isNotEmpty)
            ? record.visitReason!
            : 'Consulta Médica');

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      child: InkWell(
        onTap: () => _showMedicalRecordDetails(context, record),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.03) : const Color(0xFFF9FAFB),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.white, width: 2),
            boxShadow: isDark ? [] : [
              BoxShadow(
                color: const Color(0xFF9CA3AF).withOpacity(0.15),
                blurRadius: 12,
                offset: const Offset(0, 4),
              )
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mainTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF111827),
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(Icons.calendar_month_rounded, size: 14, color: isDark ? Colors.white54 : const Color(0xFF6B7280)),
                        const SizedBox(width: 4),
                        Text(
                          record.visitDate ?? 'N/A',
                          style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : const Color(0xFF4B5563), fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: isDark ? Colors.white10 : Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: isDark ? [] : [
                    BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))
                  ],
                ),
                child: const Icon(Icons.arrow_forward_ios_rounded, size: 14, color: AppTheme.primaryColor),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 24),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.02) : AppTheme.neutral100.withOpacity(0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.05) : AppTheme.neutral200.withOpacity(0.5),
          style: BorderStyle.solid,
        ),
      ),
      child: Column(
        children: [
          Icon(Icons.inbox_outlined, size: 40, color: AppTheme.neutral400.withOpacity(0.7)),
          const SizedBox(height: 16),
          Text(
            message, 
            style: const TextStyle(color: AppTheme.neutral500, fontSize: 14, fontWeight: FontWeight.w500),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildChartsTab(List<VitalsData> history) {
    bool isDark = Theme.of(context).brightness == Brightness.dark;
    
    if (history.isEmpty) {
      return Center(
        child: Text('No hay datos suficientes para graficar.', 
          style: TextStyle(color: isDark ? Colors.white70 : AppTheme.neutral500)),
      );
    }
    
    // Apply filter
    List<VitalsData> filteredHistory = List.from(history);
    if (_chartFilter == '5') {
      filteredHistory = history.take(5).toList();
    } else if (_chartFilter != 'all') {
      DateTime? startDate;
      DateTime? endDate;
      
      if (_chartFilter == 'custom') {
        startDate = _chartStartDate;
        endDate = _chartEndDate;
      } else {
        final now = DateTime.now();
        int days = 30;
        if (_chartFilter == '3m') days = 90;
        if (_chartFilter == '6m') days = 180;
        startDate = now.subtract(Duration(days: days));
        endDate = now;
      }
      
      if (startDate != null) {
        filteredHistory = history.where((v) {
          if (v.date == null) return false;
          try {
            DateTime d;
            if (v.date!.contains('-') && v.date!.split('-')[0].length == 4) {
               d = DateTime.parse(v.date!);
            } else {
               final parts = v.date!.split(' ')[0].split('-');
               if (parts.length >= 3) {
                  d = DateTime(int.parse(parts[2]), int.parse(parts[1]), int.parse(parts[0]));
               } else {
                  return false;
               }
            }
            // Ignore time for custom filter comparisons
            final compareDate = DateTime(d.year, d.month, d.day);
            final sDate = DateTime(startDate!.year, startDate!.month, startDate!.day);
            
            if (compareDate.isBefore(sDate)) return false;
            if (endDate != null) {
               final eDate = DateTime(endDate!.year, endDate!.month, endDate!.day);
               if (compareDate.isAfter(eDate)) return false;
            }
            return true;
          } catch (e) {
            return false;
          }
        }).toList();
      }
    }
    
    if (filteredHistory.isEmpty) {
        // Fallback if filter leaves no data
        filteredHistory = history.take(5).toList();
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Evolución de Signos Vitales', 
                      style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: isDark ? Colors.white : AppTheme.neutral900)),
                    const SizedBox(height: 8),
                    Text('Gráficos basados en tu historial.', 
                      style: TextStyle(fontSize: 14, color: AppTheme.neutral500)),
                  ],
                ),
              ),
              Container(
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: isDark ? const Color(0xFF333333) : AppTheme.neutral200),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _chartFilter,
                    icon: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppTheme.primaryColor),
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: isDark ? Colors.white : AppTheme.neutral900),
                    dropdownColor: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                    onChanged: (String? newValue) async {
                      if (newValue != null) {
                        if (newValue == 'custom') {
                          final initialRange = DateTimeRange(
                            start: _chartStartDate ?? DateTime.now().subtract(const Duration(days: 30)),
                            end: _chartEndDate ?? DateTime.now(),
                          );
                          final picked = await showDateRangePicker(
                            context: context,
                            initialDateRange: initialRange,
                            firstDate: DateTime(2000),
                            lastDate: DateTime.now(),
                            builder: (context, child) {
                              return Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: Theme.of(context).colorScheme.copyWith(
                                    primary: AppTheme.primaryColor,
                                    onPrimary: Colors.white,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) {
                            setState(() {
                              _chartFilter = 'custom';
                              _chartStartDate = picked.start;
                              _chartEndDate = picked.end;
                            });
                          }
                        } else {
                          setState(() {
                            _chartFilter = newValue;
                          });
                        }
                      }
                    },
                    items: [
                      const DropdownMenuItem(value: '5', child: Text('Últimas 5')),
                      const DropdownMenuItem(value: '1m', child: Text('Último mes')),
                      const DropdownMenuItem(value: '3m', child: Text('Últimos 3 meses')),
                      const DropdownMenuItem(value: '6m', child: Text('Últimos 6 meses')),
                      const DropdownMenuItem(value: 'all', child: Text('Todas')),
                      DropdownMenuItem(
                        value: 'custom', 
                        child: Text(_chartFilter == 'custom' && _chartStartDate != null && _chartEndDate != null 
                          ? '${_chartStartDate!.day}/${_chartStartDate!.month} - ${_chartEndDate!.day}/${_chartEndDate!.month}' 
                          : 'Personalizado...')
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          
          const SizedBox(height: 24),
          
          _buildLineChart('Tensión Arterial', 'Variación en mmHg', Icons.monitor_heart_rounded, filteredHistory, isDark, 
            (v) {
              if (v.tensionArterial == null) return null;
              final parts = v.tensionArterial!.split('/');
              if (parts.isNotEmpty) return double.tryParse(parts[0]);
              return null;
            }, const Color(0xFF1E88E5), healthyRange: [90, 120]),
          const SizedBox(height: 20),
          
          _buildLineChart('Glucosa', 'Variación en mg/dL', Icons.science_rounded, filteredHistory, isDark, 
            (v) => v.glucosa != null ? double.tryParse(v.glucosa.toString()) : null, const Color(0xFF558B2F), healthyRange: [70, 100]),
          const SizedBox(height: 20),
          
          _buildLineChart('Frec. Cardíaca', 'Variación en lpm', Icons.favorite_rounded, filteredHistory, isDark, 
            (v) => v.frecuenciaCardiaca != null ? double.tryParse(v.frecuenciaCardiaca.toString()) : null, const Color(0xFFC2185B)),
          const SizedBox(height: 20),
          
          _buildLineChart('Frec. Respiratoria', 'Variación en rpm', Icons.air_rounded, filteredHistory, isDark, 
            (v) => v.frecuenciaRespiratoria != null ? double.tryParse(v.frecuenciaRespiratoria.toString()) : null, const Color(0xFF2E7D32)),
          const SizedBox(height: 20),
          
          _buildLineChart('Saturación O2', 'Variación en %', Icons.air_rounded, filteredHistory, isDark, 
            (v) => v.saturacionOxigeno != null ? double.tryParse(v.saturacionOxigeno.toString()) : null, const Color(0xFF006064)),
          const SizedBox(height: 20),
          
          _buildLineChart('Peso', 'Variación en kg', Icons.monitor_weight_outlined, filteredHistory, isDark, 
            (v) => v.peso != null ? double.tryParse(v.peso.toString()) : null, const Color(0xFF455A64), isCurved: true),
          
          const SizedBox(height: 120),
        ],
      ),
    );
  }

  Widget _buildLineChart(String title, String subtitle, IconData icon, List<VitalsData> history, bool isDark, double? Function(VitalsData) extractor, Color lineColor, {bool isCurved = true, List<double>? healthyRange}) {
    // Reverse history to show chronological order left-to-right
    final chronoHistory = history.reversed.toList();
    
    final spots = <FlSpot>[];
    for (int i = 0; i < chronoHistory.length; i++) {
      final val = extractor(chronoHistory[i]);
      if (val != null) {
        spots.add(FlSpot(i.toDouble(), val));
      }
    }

    Widget content;
    if (spots.isEmpty) {
      content = Container(
        height: 180,
        width: double.infinity,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.02) : AppTheme.neutral50,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text('No hay datos', style: TextStyle(color: AppTheme.neutral400)),
        ),
      );
    } else {
      final barData = LineChartBarData(
        showingIndicators: spots.isNotEmpty ? [spots.length - 1] : [],
        spots: spots,
        isCurved: isCurved,
        color: lineColor,
        barWidth: 3,
        isStrokeCapRound: true,
        dotData: const FlDotData(show: true),
        belowBarData: BarAreaData(
          show: true,
          color: lineColor.withOpacity(0.15),
        ),
      );

      content = SizedBox(
        height: 180,
        child: LineChart(
          LineChartData(
            lineTouchData: LineTouchData(
              enabled: false,
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (touchedSpot) => Colors.transparent,
                tooltipPadding: const EdgeInsets.all(0),
                tooltipMargin: 8,
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((touchedSpot) {
                    return LineTooltipItem(
                      touchedSpot.y.toString(),
                      TextStyle(
                        color: lineColor,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        shadows: const [
                          Shadow(offset: Offset(-1, -1), color: Colors.white),
                          Shadow(offset: Offset(1, -1), color: Colors.white),
                          Shadow(offset: Offset(1, 1), color: Colors.white),
                          Shadow(offset: Offset(-1, 1), color: Colors.white),
                        ],
                      ),
                    );
                  }).toList();
                },
              ),
            ),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: 20,
              getDrawingHorizontalLine: (value) => FlLine(
                color: isDark ? Colors.white10 : AppTheme.neutral200,
                strokeWidth: 1,
              ),
            ),
            titlesData: FlTitlesData(
              show: true,
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    if (value != value.toInt().toDouble()) return const SizedBox();
                    final index = value.toInt();
                    if (index < 0 || index >= chronoHistory.length) return const SizedBox();
                    final date = chronoHistory[index].date ?? '';
                    String shortDate = date;
                    if (date.length >= 5) {
                      final parts = date.split('-');
                      if (parts.length >= 2) {
                        final day = parts[0];
                        final monthStr = parts[1];
                        final months = ['', 'Ene', 'Feb', 'Mar', 'Abr', 'May', 'Jun', 'Jul', 'Ago', 'Sep', 'Oct', 'Nov', 'Dic'];
                        final mIdx = int.tryParse(monthStr) ?? 0;
                        if (mIdx > 0 && mIdx <= 12) {
                          shortDate = '$day ${months[mIdx]}';
                        } else {
                          shortDate = date.substring(0, 5);
                        }
                      } else {
                        shortDate = date.substring(0, 5);
                      }
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 8.0),
                      child: Text(shortDate, style: TextStyle(color: isDark ? Colors.white54 : AppTheme.neutral500, fontSize: 10)),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 32,
                  getTitlesWidget: (value, meta) {
                    return Text(value.toInt().toString(), style: TextStyle(color: isDark ? Colors.white54 : AppTheme.neutral500, fontSize: 10));
                  },
                ),
              ),
            ),
            borderData: FlBorderData(show: false),
            extraLinesData: ExtraLinesData(
              extraLinesOnTop: false,
              horizontalLines: healthyRange != null ? [
                HorizontalLine(
                  y: healthyRange[0],
                  color: (isDark ? Colors.white : Colors.black).withOpacity(0.2),
                  strokeWidth: 1,
                  dashArray: [4, 4],
                  label: HorizontalLineLabel(
                    show: true,
                    alignment: Alignment.bottomRight,
                    padding: const EdgeInsets.only(right: 4, bottom: 2),
                    style: TextStyle(color: (isDark ? Colors.white : Colors.black).withOpacity(0.5), fontSize: 10),
                    labelResolver: (line) => 'Min',
                  ),
                ),
                HorizontalLine(
                  y: healthyRange[1],
                  color: (isDark ? Colors.white : Colors.black).withOpacity(0.2),
                  strokeWidth: 1,
                  dashArray: [4, 4],
                  label: HorizontalLineLabel(
                    show: true,
                    alignment: Alignment.topRight,
                    padding: const EdgeInsets.only(right: 4, top: 2),
                    style: TextStyle(color: (isDark ? Colors.white : Colors.black).withOpacity(0.5), fontSize: 10),
                    labelResolver: (line) => 'Max',
                  ),
                ),
              ] : [],
            ),
            showingTooltipIndicators: spots.isNotEmpty ? [
              ShowingTooltipIndicators([
                LineBarSpot(barData, 0, spots.last),
              ])
            ] : [],
            lineBarsData: [barData],
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isDark ? const Color(0xFF333333) : AppTheme.neutral200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: lineColor, size: 20),
              const SizedBox(width: 8),
              Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: isDark ? Colors.white : AppTheme.neutral900)),
            ],
          ),
          const SizedBox(height: 4),
          Text(subtitle, style: const TextStyle(fontSize: 12, color: AppTheme.neutral500)),
          const SizedBox(height: 24),
          content,
        ],
      ),
    );
  }

}
