import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/providers/api_client_notifier.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/providers/global_providers.dart';
import '../../../core/widgets/toast_alerts.dart';
import '../../../core/widgets/cl_backdrop.dart';
import '../../../core/widgets/cl_components.dart';
import '../../../core/utils/cl_formatters.dart';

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

    int selectionIndex = result.length;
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
  final String? inbodyUrl;
  final String? emergencySocioId;
  final String? emergencyContactName;
  final String? emergencyContactRelationship;
  final String? emergencyContactPhone;

  HealthInfo({
    this.bloodType,
    this.allergies,
    this.conditions,
    this.activeMedications,
    this.familyHistory,
    this.surgicalHistory,
    this.medicalNotes,
    this.inbodyUrl,
    this.emergencySocioId,
    this.emergencyContactName,
    this.emergencyContactRelationship,
    this.emergencyContactPhone,
  });

  factory HealthInfo.fromJson(Map<String, dynamic> json) {
    return HealthInfo(
      bloodType: json['blood_type']?.toString(),
      allergies: json['allergies']?.toString(),
      conditions: (json['chronic_conditions'] ??
              json['conditions'] ??
              json['antecedentes_enfermedades'])
          ?.toString(),
      activeMedications: json['active_medications']?.toString(),
      familyHistory: json['family_history']?.toString(),
      surgicalHistory:
          (json['surgical_history'] ?? json['antecedentes_cirugias'])?.toString(),
      medicalNotes: (json['general_notes'] ?? json['medical_notes'])?.toString(),
      inbodyUrl: json['inbody_url']?.toString(),
      emergencySocioId: json['emergency_socio_id']?.toString(),
      emergencyContactName: json['emergency_contact_name']?.toString(),
      emergencyContactRelationship:
          (json['emergency_contact_parentesco'] ?? json['emergency_contact_relationship'])
              ?.toString(),
      emergencyContactPhone: json['emergency_contact_phone']?.toString(),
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
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      patientName: json['patient_name']?.toString(),
      visitDate: json['visit_date']?.toString(),
      locationName: json['location_name']?.toString(),
      medicalPersonnel: json['medical_personnel']?.toString(),
      visitReason: json['visit_reason']?.toString(),
      diagnosis: json['diagnosis']?.toString(),
      treatmentPlan: json['treatment_plan']?.toString(),
      padecimientoActual: json['padecimiento_actual']?.toString(),
      exploracionFisica: json['exploracion_fisica']?.toString(),
      notasEnfermeria: json['notas_enfermeria']?.toString(),
      vitals: json['vitals'] is Map
          ? Map<String, dynamic>.from(json['vitals'] as Map)
          : null,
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
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name']?.toString() ?? 'Familiar',
      age: json['age'] is int ? json['age'] : int.tryParse(json['age']?.toString() ?? ''),
      phone: json['phone']?.toString(),
      relationship: json['relationship']?.toString(),
    );
  }
}

class VitalsData {
  final String? date;
  final String? locationName;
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
    this.locationName,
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
      locationName: json['location_name']?.toString(),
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
      healthInfo: json['health_info'] != null
          ? HealthInfo.fromJson(Map<String, dynamic>.from(json['health_info']))
          : null,
      canEditMedicalData: json['can_edit_medical_data'] == true,
      vitals: json['vitals'] != null
          ? VitalsData.fromJson(Map<String, dynamic>.from(json['vitals']))
          : null,
      vitalsHistory: (json['vitals_history'] as List?)
              ?.map((e) => VitalsData.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
      medicalRecords: (json['medical_records'] as List?)
              ?.map((e) => MedicalRecord.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
      familyMembers: (json['family_members'] as List?)
              ?.map((e) => FamilyMember.fromJson(Map<String, dynamic>.from(e)))
              .toList() ??
          [],
    );
  }
}

// ----- Clinical Evaluation & Formatting Helpers -----
class _VitalEvaluation {
  final String displayValue;
  final String unit;
  final bool hasData;
  final bool isInRange;
  final String statusLabel;
  final ClBadgeVariant badgeVariant;
  final String rangeDescription;
  final double? numericValue;

  const _VitalEvaluation({
    required this.displayValue,
    required this.unit,
    required this.hasData,
    required this.isInRange,
    required this.statusLabel,
    required this.badgeVariant,
    required this.rangeDescription,
    this.numericValue,
  });
}

class _HealthRules {
  static DateTime? parseDate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    final clean = raw.trim();
    final datePart = clean.split(' ').first;
    final parts = datePart.split(RegExp(r'[-/]'));
    if (parts.length == 3) {
      if (parts[0].length == 4) {
        final y = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final d = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) return DateTime(y, m, d);
      } else {
        final d = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        final y = int.tryParse(parts[2]);
        if (y != null && m != null && d != null) return DateTime(y, m, d);
      }
    }
    return DateTime.tryParse(clean);
  }

  static String formatShortDate(String? raw) {
    final dt = parseDate(raw);
    if (dt == null) return raw ?? 'Reciente';
    return ClFormatters.shortDate(dt);
  }

  static String monthHeader(DateTime dt) {
    const months = [
      'ENERO',
      'FEBRERO',
      'MARZO',
      'ABRIL',
      'MAYO',
      'JUNIO',
      'JULIO',
      'AGOSTO',
      'SEPTIEMBRE',
      'OCTUBRE',
      'NOVIEMBRE',
      'DICIEMBRE',
    ];
    final m = months[(dt.month - 1).clamp(0, 11)];
    if (dt.year != DateTime.now().year) {
      return '$m ${dt.year}';
    }
    return m;
  }

  static String cleanMedicalText(String? raw, {String fallback = 'Consulta de rutina'}) {
    if (raw == null) return fallback;
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed.toLowerCase() == 'null' ||
        trimmed.toLowerCase() == 'n/a') {
      return fallback;
    }
    return ClFormatters.activityName(trimmed);
  }

  static String formatDoctorName(String? raw) {
    if (raw == null || raw.trim().isEmpty) return '';
    final lower = raw.trim().toLowerCase();
    if (lower == 'no asignado' ||
        lower == 'netsuite sync' ||
        lower == 'servicio médico' ||
        lower == 'servicio medico' ||
        lower == 'médico asignado' ||
        lower == 'medico asignado') {
      return '';
    }
    final clean = ClFormatters.professorName(raw);
    if (clean.toLowerCase().startsWith('dr.') || clean.toLowerCase().startsWith('dra.')) {
      return clean;
    }
    return 'Dr. $clean';
  }

  static String formatMaskedPhone(String? raw) {
    if (raw == null) return '';
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length >= 10) {
      final last10 = digits.substring(digits.length - 10);
      final prefix = last10.substring(0, 2);
      final suffix = last10.substring(6);
      return '$prefix •••• $suffix';
    }
    return raw;
  }

  static String formatWeightHeight(dynamic pesoRaw, dynamic alturaRaw) {
    double? p = pesoRaw != null ? double.tryParse(pesoRaw.toString()) : null;
    double? a = alturaRaw != null ? double.tryParse(alturaRaw.toString()) : null;
    if (p != null && p <= 0) p = null;
    if (a != null && a <= 0) a = null;
    if (p == null && a == null) return 'Sin registro';

    // Si la talla viene en centímetros (ej. 170), convertir a metros (1.70)
    if (a != null && a > 3.0) {
      a = a / 100.0;
    }

    final parts = <String>[];
    if (p != null) {
      final pStr = p == p.roundToDouble() ? p.toInt().toString() : p.toStringAsFixed(1);
      parts.add('$pStr kg');
    }
    if (a != null) {
      parts.add('${a.toStringAsFixed(2)} m');
    }
    return parts.join(' · ');
  }

  static _VitalEvaluation evaluateBloodPressure(String? raw) {
    if (raw == null || raw.trim().isEmpty || raw.trim() == 'null') {
      return const _VitalEvaluation(
        displayValue: 'Sin registro',
        unit: 'mmHg',
        hasData: false,
        isInRange: true,
        statusLabel: 'Sin registro',
        badgeVariant: ClBadgeVariant.neutral,
        rangeDescription: 'Tu rango: 90 a 130',
      );
    }
    final clean = raw.trim();
    final parts = clean.split('/');
    final sys = double.tryParse(parts.first.trim());
    final dia = parts.length > 1 ? double.tryParse(parts[1].trim()) : null;

    if (sys == null || sys <= 0) {
      return const _VitalEvaluation(
        displayValue: 'Sin registro',
        unit: 'mmHg',
        hasData: false,
        isInRange: true,
        statusLabel: 'Sin registro',
        badgeVariant: ClBadgeVariant.neutral,
        rangeDescription: 'Tu rango: 90 a 130',
      );
    }

    final inRange = sys >= 90 && sys <= 130 && (dia == null || (dia >= 60 && dia <= 85));
    return _VitalEvaluation(
      displayValue: clean,
      unit: 'mmHg',
      hasData: true,
      isInRange: inRange,
      statusLabel: inRange ? 'En rango' : 'Fuera de rango',
      badgeVariant: inRange ? ClBadgeVariant.success : ClBadgeVariant.error,
      rangeDescription: 'Tu rango: 90 a 130',
      numericValue: sys,
    );
  }

  static _VitalEvaluation evaluateGlucose(dynamic raw) {
    final val = raw != null ? double.tryParse(raw.toString()) : null;
    if (val == null || val <= 0) {
      return const _VitalEvaluation(
        displayValue: 'Sin registro',
        unit: 'mg/dL',
        hasData: false,
        isInRange: true,
        statusLabel: 'Sin registro',
        badgeVariant: ClBadgeVariant.neutral,
        rangeDescription: 'Tu rango: 70 a 110',
      );
    }
    final inRange = val >= 70 && val <= 110;
    final str = val == val.roundToDouble() ? val.toInt().toString() : val.toStringAsFixed(0);
    return _VitalEvaluation(
      displayValue: str,
      unit: 'mg/dL',
      hasData: true,
      isInRange: inRange,
      statusLabel: inRange ? 'En rango' : 'Fuera de rango',
      badgeVariant: inRange ? ClBadgeVariant.success : ClBadgeVariant.error,
      rangeDescription: 'Tu rango: 70 a 110',
      numericValue: val,
    );
  }

  static _VitalEvaluation evaluateHeartRate(dynamic raw) {
    final val = raw != null ? double.tryParse(raw.toString()) : null;
    if (val == null || val <= 0) {
      return const _VitalEvaluation(
        displayValue: 'Sin registro',
        unit: 'lpm',
        hasData: false,
        isInRange: true,
        statusLabel: 'Sin registro',
        badgeVariant: ClBadgeVariant.neutral,
        rangeDescription: 'Tu rango: 60 a 100',
      );
    }
    final inRange = val >= 60 && val <= 100;
    return _VitalEvaluation(
      displayValue: val.round().toString(),
      unit: 'lpm',
      hasData: true,
      isInRange: inRange,
      statusLabel: inRange ? 'En rango' : 'Fuera de rango',
      badgeVariant: inRange ? ClBadgeVariant.success : ClBadgeVariant.error,
      rangeDescription: 'Tu rango: 60 a 100',
      numericValue: val,
    );
  }

  static _VitalEvaluation evaluateSpo2(dynamic raw) {
    double? val = raw != null ? double.tryParse(raw.toString()) : null;
    if (val == null || val <= 0) {
      return const _VitalEvaluation(
        displayValue: 'Sin registro',
        unit: '%',
        hasData: false,
        isInRange: true,
        statusLabel: 'Sin registro',
        badgeVariant: ClBadgeVariant.neutral,
        rangeDescription: 'Tu rango: 92 a 100',
      );
    }
    if (val <= 1.0) {
      val = val * 100.0;
    }
    final inRange = val >= 92 && val <= 100;
    return _VitalEvaluation(
      displayValue: val.round().toString(),
      unit: '%',
      hasData: true,
      isInRange: inRange,
      statusLabel: inRange ? 'En rango' : 'Fuera de rango',
      badgeVariant: inRange ? ClBadgeVariant.success : ClBadgeVariant.error,
      rangeDescription: 'Tu rango: 92 a 100',
      numericValue: val,
    );
  }

  static _VitalEvaluation evaluateTemperature(dynamic raw) {
    final val = raw != null ? double.tryParse(raw.toString()) : null;
    if (val == null || val <= 0) {
      return const _VitalEvaluation(
        displayValue: 'Sin registro',
        unit: '°C',
        hasData: false,
        isInRange: true,
        statusLabel: 'Sin registro',
        badgeVariant: ClBadgeVariant.neutral,
        rangeDescription: 'Tu rango: 35.5 a 37.4',
      );
    }
    final inRange = val >= 35.5 && val <= 37.4;
    return _VitalEvaluation(
      displayValue: val.toStringAsFixed(1),
      unit: '°C',
      hasData: true,
      isInRange: inRange,
      statusLabel: inRange ? 'En rango' : 'Fuera de rango',
      badgeVariant: inRange ? ClBadgeVariant.success : ClBadgeVariant.error,
      rangeDescription: 'Tu rango: 35.5 a 37.4',
      numericValue: val,
    );
  }

  static _VitalEvaluation evaluateImc(dynamic raw, {dynamic peso, dynamic talla}) {
    double? val = raw != null ? double.tryParse(raw.toString()) : null;
    if ((val == null || val <= 0) && peso != null && talla != null) {
      final p = double.tryParse(peso.toString());
      double? t = double.tryParse(talla.toString());
      if (p != null && p > 0 && t != null && t > 0) {
        if (t > 3.0) t = t / 100.0;
        val = p / (t * t);
      }
    }
    if (val == null || val <= 0) {
      return const _VitalEvaluation(
        displayValue: 'Sin registro',
        unit: '',
        hasData: false,
        isInRange: true,
        statusLabel: 'Sin registro',
        badgeVariant: ClBadgeVariant.neutral,
        rangeDescription: 'Tu rango: 18.5 a 25.0',
      );
    }
    final inRange = val >= 18.5 && val <= 25.5;
    return _VitalEvaluation(
      displayValue: val.toStringAsFixed(1),
      unit: '',
      hasData: true,
      isInRange: inRange,
      statusLabel: inRange ? 'En rango' : 'Fuera de rango',
      badgeVariant: inRange ? ClBadgeVariant.success : ClBadgeVariant.error,
      rangeDescription: 'Tu rango: 18.5 a 25.0',
      numericValue: val,
    );
  }
}

// ----- Providers -----
final selectedHealthSocioIdProvider = StateProvider<String?>((ref) => null);

final healthProvider = FutureProvider.autoDispose<HealthData>((ref) async {
  final apiClient = ref.watch(apiClientNotifierProvider);
  final prefs = ref.watch(sharedPreferencesProvider);
  final currentMember = ref.watch(authProvider);
  final selectedSocioId = ref.watch(selectedHealthSocioIdProvider);

  if (apiClient.token == null || apiClient.token!.isEmpty) {
    return HealthData(medicalRecords: [], familyMembers: []);
  }

  final effectiveId = (selectedSocioId != null && selectedSocioId.isNotEmpty)
      ? selectedSocioId
      : (currentMember?.id ?? 'me');
  final cacheKey = 'cache_health_data_v1_$effectiveId';

  final queryParams = <String, dynamic>{
    '_t': DateTime.now().millisecondsSinceEpoch,
  };
  if (selectedSocioId != null && selectedSocioId.isNotEmpty) {
    queryParams['socio_id'] = selectedSocioId;
  }

  // Si existe caché local, devolverlo instantáneamente al dar F5 y actualizar en segundo plano
  final cachedRaw = prefs.getString(cacheKey);
  if (cachedRaw != null && cachedRaw.isNotEmpty) {
    Future.microtask(() async {
      try {
        final res = await apiClient.dio.get(
          'arzsuite/health',
          queryParameters: queryParams,
        );
        var resData = res.data;
        if (resData is String) resData = jsonDecode(resData);
        if (res.statusCode == 200 && resData['success'] == true) {
          final newJson = jsonEncode(resData['data']);
          if (newJson != cachedRaw) {
            await prefs.setString(cacheKey, newJson);
            ref.invalidateSelf();
          }
        }
      } catch (_) {}
    });
    try {
      final decoded = Map<String, dynamic>.from(jsonDecode(cachedRaw));
      return HealthData.fromJson(decoded);
    } catch (_) {}
  }

  final response = await apiClient.dio.get(
    'arzsuite/health',
    queryParameters: queryParams,
  );

  var responseData = response.data;
  if (responseData is String) {
    responseData = jsonDecode(responseData);
  }

  if (response.statusCode == 200 && responseData['success'] == true) {
    final dataMap = Map<String, dynamic>.from(responseData['data']);
    await prefs.setString(cacheKey, jsonEncode(dataMap));
    return HealthData.fromJson(dataMap);
  } else {
    throw Exception(responseData['message'] ?? 'Error al obtener información de salud');
  }
});

// ----- View -----
/// Recorrido 05 · Salud (Pantallas 5.1 Resumen, 5.2 Datos generales, 5.3 Consultas,
/// 5.4 Detalle de consulta, 5.5 Evolución, 5.6 Evolución con una sola consulta,
/// y 7.1 / 7.2 Estados de carga y sin conexión).
class HealthView extends ConsumerStatefulWidget {
  const HealthView({super.key});

  @override
  ConsumerState<HealthView> createState() => _HealthViewState();
}

class _HealthViewState extends ConsumerState<HealthView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  bool _isInit = false;
  String? _lastInitedSocioId;
  HealthData? _cachedData;

  // Info Médica Controllers (cuando can_edit_medical_data = true)
  final _bloodTypeCtrl = TextEditingController();
  final _allergiesCtrl = TextEditingController();
  final _conditionsCtrl = TextEditingController();
  final _activeMedicationsCtrl = TextEditingController();
  final _familyHistoryCtrl = TextEditingController();
  final _surgicalHistoryCtrl = TextEditingController();
  final _medicalNotesCtrl = TextEditingController();
  final _emergencyNameCtrl = TextEditingController();
  final _emergencyPhoneCtrl = TextEditingController();

  String? _selectedContactId;

  // Filtros de periodo (5.3 Consultas y 5.5 Evolución): '1m', '3m', '6m', '1y'
  String _consultasPeriod = '3m';
  String _evolucionPeriod = '3m';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      if (mounted && !_tabController.indexIsChanging) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _bloodTypeCtrl.dispose();
    _allergiesCtrl.dispose();
    _conditionsCtrl.dispose();
    _activeMedicationsCtrl.dispose();
    _familyHistoryCtrl.dispose();
    _surgicalHistoryCtrl.dispose();
    _medicalNotesCtrl.dispose();
    _emergencyNameCtrl.dispose();
    _emergencyPhoneCtrl.dispose();
    super.dispose();
  }

  void _initControllers(
    HealthInfo? info,
    List<FamilyMember> familyMembers,
    String? activeSocioId,
  ) {
    if (_isInit && _lastInitedSocioId == activeSocioId) return;
    _lastInitedSocioId = activeSocioId;

    _bloodTypeCtrl.text = info?.bloodType ?? '';
    _allergiesCtrl.text = info?.allergies ?? '';
    _conditionsCtrl.text = info?.conditions ?? '';
    _activeMedicationsCtrl.text = info?.activeMedications ?? '';
    _familyHistoryCtrl.text = info?.familyHistory ?? '';
    _surgicalHistoryCtrl.text = info?.surgicalHistory ?? '';
    _medicalNotesCtrl.text = info?.medicalNotes ?? '';

    final eName = info?.emergencyContactName ?? '';
    _emergencyNameCtrl.text = eName;

    String phone = info?.emergencyContactPhone ?? '';
    phone = phone.replaceAll(RegExp(r'\D'), '');
    if (phone.length > 10) phone = phone.substring(phone.length - 10);
    String formattedPhone = '';
    for (int i = 0; i < phone.length; i++) {
      if (i == 2 || i == 6) formattedPhone += '-';
      formattedPhone += phone[i];
    }
    _emergencyPhoneCtrl.text = formattedPhone;

    if (info?.emergencySocioId != null && info!.emergencySocioId!.isNotEmpty) {
      _selectedContactId = info.emergencySocioId;
    } else if (eName.isNotEmpty) {
      final match = familyMembers
          .where((m) => m.name.toLowerCase() == eName.toLowerCase())
          .firstOrNull;
      if (match != null) {
        _selectedContactId = match.id.toString();
      } else {
        _selectedContactId = 'externo';
      }
    } else {
      _selectedContactId = null;
    }

    _isInit = true;
  }

  Future<void> _saveHealthInfo() async {
    try {
      final apiClient = ref.read(apiClientNotifierProvider);
      if (apiClient == null) throw Exception('API no disponible');

      if (_selectedContactId == null &&
          (_emergencyNameCtrl.text.isNotEmpty || _emergencyPhoneCtrl.text.isNotEmpty)) {
        ToastAlerts.showError(
          context,
          'Por favor, selecciona un tipo de contacto de emergencia',
        );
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
      ToastAlerts.showError(
        context,
        'No se pudo guardar. Verifica tus permisos o conexión.',
      );
    }
  }

  void _openCarnet() {
    final currentMember = ref.read(authProvider);
    if (currentMember != null) {
      final cleanName = ClFormatters.memberName(
        '${currentMember.firstName} ${currentMember.lastName}',
      );
      final memberNum = currentMember.membershipNumber;
      showClCarnetSheet(
        context: context,
        fullName: cleanName,
        memberNumber: memberNum,
        roleLabel: currentMember.isTitular ? 'Socio titular' : 'Asociado',
        qrWidget: QrImageView(
          data: 'MEMBER:$memberNum:${currentMember.id}',
          version: QrVersions.auto,
          size: 210,
          padding: EdgeInsets.zero,
        ),
      );
    }
  }

  void _showMemberPickerSheet(List<FamilyMember> familyMembers) {
    final currentMember = ref.read(authProvider);
    final selectedId = ref.read(selectedHealthSocioIdProvider);
    final myId = currentMember?.id ?? '';
    final myFullName = ClFormatters.memberName(
      '${currentMember?.firstName ?? 'Socio'} ${currentMember?.lastName ?? ''}',
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final cs = Theme.of(ctx).colorScheme;
        final tt = Theme.of(ctx).textTheme;
        return Container(
          padding: const EdgeInsets.fromLTRB(
            ClTokens.space6,
            ClTokens.space4,
            ClTokens.space6,
            ClTokens.space8,
          ),
          decoration: BoxDecoration(
            color: cs.surfaceContainerLow,
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(ClTokens.radiusExtraLarge),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: cs.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: ClTokens.space5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: ClTokens.space2),
                  child: Text(
                    'Salud de tu familia',
                    style: tt.headlineSmall?.copyWith(color: cs.onSurface),
                  ),
                ),
                const SizedBox(height: ClTokens.space4),
                ClListItem(
                  icon: Icons.person_outline_rounded,
                  title: myFullName,
                  subtitle: (currentMember?.isTitular ?? true) ? 'Socio titular' : 'Mi perfil',
                  trailing: (selectedId == null || selectedId == myId)
                      ? Icon(Icons.check_circle_rounded, color: cs.primary)
                      : null,
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _isInit = false;
                    ref.read(selectedHealthSocioIdProvider.notifier).state = null;
                  },
                ),
                ...familyMembers.map((fam) {
                  final famClean = ClFormatters.memberName(fam.name);
                  final isSel = selectedId == fam.id.toString();
                  return Column(
                    children: [
                      const Divider(height: 1),
                      ClListItem(
                        icon: Icons.person_outline_rounded,
                        title: famClean,
                        subtitle: ClFormatters.activityName(fam.relationship ?? 'Familiar'),
                        trailing: isSel
                            ? Icon(Icons.check_circle_rounded, color: cs.primary)
                            : null,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _isInit = false;
                          ref.read(selectedHealthSocioIdProvider.notifier).state =
                              fam.id.toString();
                        },
                      ),
                    ],
                  );
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final healthAsyncValue = ref.watch(healthProvider);
    final currentMember = ref.watch(authProvider);
    final selectedSocioId = ref.watch(selectedHealthSocioIdProvider);
    final canPop = Navigator.of(context).canPop();

    if (healthAsyncValue.hasValue && healthAsyncValue.value != null) {
      _cachedData = healthAsyncValue.value;
    }
    final familyList =
        healthAsyncValue.valueOrNull?.familyMembers ?? _cachedData?.familyMembers ?? [];

    String activeFirstName = 'Socio';
    if (selectedSocioId != null && selectedSocioId != currentMember?.id) {
      final match =
          familyList.where((m) => m.id.toString() == selectedSocioId).firstOrNull;
      if (match != null) {
        activeFirstName = ClFormatters.memberName(match.name).split(' ').first;
      }
    } else if (currentMember != null) {
      final clean = ClFormatters.memberName(currentMember.firstName);
      if (clean.isNotEmpty) {
        activeFirstName = clean.split(' ').first;
      }
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: ClBackdrop(
        child: NestedScrollView(
          headerSliverBuilder: (ctx, innerBoxIsScrolled) => [
            SliverToBoxAdapter(
              child: _buildHeroHeader(
                context: context,
                canPop: canPop,
                activeFirstName: activeFirstName,
                familyMembers: familyList,
              ),
            ),
          ],
          body: healthAsyncValue.when(
            data: (data) {
              if (!healthAsyncValue.isLoading && !healthAsyncValue.isRefreshing) {
                _initControllers(data.healthInfo, data.familyMembers, selectedSocioId);
              }
              return TabBarView(
                controller: _tabController,
                children: [
                  _buildHealthInfoTab(
                    data.healthInfo,
                    data.canEditMedicalData,
                    data.familyMembers,
                    data.vitals,
                    data.vitalsHistory,
                    data.medicalRecords,
                  ),
                  _buildMedicalRecordsTab(data.medicalRecords, data.healthInfo),
                  _buildChartsTab(data.vitalsHistory, data.medicalRecords),
                ],
              );
            },
            loading: () => TabBarView(
              controller: _tabController,
              children: [
                _buildLoadingSkeleton(context),
                _buildConsultasLoadingSkeleton(context),
                _buildEvolucionLoadingSkeleton(context),
              ],
            ),
            error: (err, stack) => _buildOfflineOrErrorState(context, err),
          ),
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // ENCABEZADO HERO CON FOTO + PÍLDORA DE MIEMBRO + SELECTOR SEGMENTADO (5.1)
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildHeroHeader({
    required BuildContext context,
    required bool canPop,
    required String activeFirstName,
    required List<FamilyMember> familyMembers,
  }) {
    final tt = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          children: [
            const ClHeroCover(
              height: 232,
              title: '',
              backgroundWidget: _HealthHeroPhotoBackground(),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: canPop
                  ? ClDetailTopBar(
                      title: 'Salud',
                      overPhoto: true,
                      actions: [
                        ClIconButton(
                          icon: Icons.qr_code_2_rounded,
                          semanticLabel: 'Mi carnet',
                          onPressed: _openCarnet,
                        ),
                      ],
                    )
                  : SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.only(top: ClTokens.space2),
                        child: ClMainTopBar(
                          onCarnetTap: _openCarnet,
                        ),
                      ),
                    ),
            ),
            Positioned(
              left: ClTokens.marginCompact,
              right: ClTokens.marginCompact,
              bottom: 42,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      'Tu salud',
                      style: tt.displaySmall?.copyWith(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: ClTokens.space3),
                  Material(
                    color: Colors.black.withValues(alpha: 0.38),
                    shape: StadiumBorder(
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.28),
                        width: 1,
                      ),
                    ),
                    child: InkWell(
                      onTap: familyMembers.isNotEmpty
                          ? () => _showMemberPickerSheet(familyMembers)
                          : null,
                      customBorder: const StadiumBorder(),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 40),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 16,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                activeFirstName,
                                style: tt.labelMedium?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              if (familyMembers.isNotEmpty) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: Colors.white,
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Transform.translate(
          offset: const Offset(0, -18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
            child: ClSegmentedControl<int>(
              values: const [0, 1, 2],
              selected: _tabController.index,
              labelBuilder: (idx) => const ['Resumen', 'Consultas', 'Evolución'][idx],
              onChanged: (idx) {
                setState(() {
                  _tabController.animateTo(idx);
                });
              },
            ),
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 7.1 SALUD · CARGANDO (Tarjetas con bloques internos en surfaceContainerHigh)
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildLoadingSkeleton(BuildContext context) {
    Widget buildVitalSkeletonCard() {
      return const ClSkeletonCard(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClSkeletonBox(width: 96, height: 12, radius: 6),
            SizedBox(height: 12),
            ClSkeletonBox(width: 82, height: 28, radius: 8),
            SizedBox(height: 14),
            ClSkeletonBox(width: 68, height: 22, radius: 8),
          ],
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ClTokens.marginCompact,
        0,
        ClTokens.marginCompact,
        ClTokens.bottomBarClearance,
      ),
      children: [
        // 1. Última visita skeleton (7.1)
        const ClSkeletonCard(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClSkeletonBox(width: 148, height: 14, radius: 7),
              SizedBox(height: 10),
              ClSkeletonBox(width: 220, height: 14, radius: 7),
            ],
          ),
        ),
        const SizedBox(height: ClTokens.space4),
        // 2. Cuadrícula 2x2 de signos vitales skeleton (7.1)
        Row(
          children: [
            Expanded(child: buildVitalSkeletonCard()),
            const SizedBox(width: ClTokens.gutter),
            Expanded(child: buildVitalSkeletonCard()),
          ],
        ),
        const SizedBox(height: ClTokens.gutter),
        Row(
          children: [
            Expanded(child: buildVitalSkeletonCard()),
            const SizedBox(width: ClTokens.gutter),
            Expanded(child: buildVitalSkeletonCard()),
          ],
        ),
        const SizedBox(height: ClTokens.space7),
        // 3. Datos generales skeleton
        const ClSkeletonBox(width: 110, height: 12, radius: 6),
        const SizedBox(height: 8),
        const ClSkeletonBox(width: 160, height: 22, radius: 8),
        const SizedBox(height: ClTokens.space4),
        const ClSkeletonCard(
          padding: EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClSkeletonBox(width: 90, height: 12, radius: 6),
              SizedBox(height: 8),
              ClSkeletonBox(width: 140, height: 16, radius: 6),
              SizedBox(height: 18),
              ClSkeletonBox(width: 80, height: 12, radius: 6),
              SizedBox(height: 8),
              ClSkeletonBox(width: 180, height: 16, radius: 6),
              SizedBox(height: 18),
              ClSkeletonBox(width: 110, height: 12, radius: 6),
              SizedBox(height: 8),
              ClSkeletonBox(width: 130, height: 16, radius: 6),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildConsultasLoadingSkeleton(BuildContext context) {
    Widget buildRecordSkeleton() {
      return const Padding(
        padding: EdgeInsets.only(bottom: ClTokens.space4),
        child: ClSkeletonCard(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              ClSkeletonBox(width: 40, height: 40, radius: 12),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClSkeletonBox(width: 180, height: 15, radius: 7),
                    SizedBox(height: 8),
                    ClSkeletonBox(width: 130, height: 12, radius: 6),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ClTokens.marginCompact,
        0,
        ClTokens.marginCompact,
        ClTokens.bottomBarClearance,
      ),
      children: [
        const Row(
          children: [
            ClSkeletonBox(width: 68, height: 40, radius: 999),
            SizedBox(width: ClTokens.space3),
            ClSkeletonBox(width: 82, height: 40, radius: 999),
            SizedBox(width: ClTokens.space3),
            ClSkeletonBox(width: 82, height: 40, radius: 999),
            SizedBox(width: ClTokens.space3),
            ClSkeletonBox(width: 68, height: 40, radius: 999),
          ],
        ),
        const SizedBox(height: ClTokens.space5),
        const ClSkeletonBox(width: 80, height: 12, radius: 6),
        const SizedBox(height: ClTokens.space3),
        buildRecordSkeleton(),
        buildRecordSkeleton(),
        buildRecordSkeleton(),
        buildRecordSkeleton(),
      ],
    );
  }

  Widget _buildEvolucionLoadingSkeleton(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ClTokens.marginCompact,
        0,
        ClTokens.marginCompact,
        ClTokens.bottomBarClearance,
      ),
      children: const [
        Row(
          children: [
            ClSkeletonBox(width: 68, height: 40, radius: 999),
            SizedBox(width: ClTokens.space3),
            ClSkeletonBox(width: 82, height: 40, radius: 999),
            SizedBox(width: ClTokens.space3),
            ClSkeletonBox(width: 82, height: 40, radius: 999),
            SizedBox(width: ClTokens.space3),
            ClSkeletonBox(width: 68, height: 40, radius: 999),
          ],
        ),
        SizedBox(height: ClTokens.space4),
        ClSkeletonCard(
          padding: EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ClSkeletonBox(width: 110, height: 12, radius: 6),
                  ClSkeletonBox(width: 72, height: 24, radius: 8),
                ],
              ),
              SizedBox(height: 10),
              ClSkeletonBox(width: 130, height: 28, radius: 8),
              SizedBox(height: 12),
              ClSkeletonBox(width: 220, height: 15, radius: 7),
              SizedBox(height: 18),
              ClSkeletonBox(height: 92, radius: 12),
              SizedBox(height: 14),
              ClSkeletonBox(width: 180, height: 12, radius: 6),
            ],
          ),
        ),
        SizedBox(height: ClTokens.space4),
        ClSkeletonCard(
          padding: EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClSkeletonBox(width: 80, height: 12, radius: 6),
              SizedBox(height: 10),
              ClSkeletonBox(width: 140, height: 24, radius: 8),
              SizedBox(height: 10),
              ClSkeletonBox(width: 210, height: 12, radius: 6),
            ],
          ),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 7.2 SALUD · SIN CONEXIÓN / ERROR
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildOfflineOrErrorState(BuildContext context, Object err) {
    final cached = _cachedData;
    final lastDate = cached?.medicalRecords.isNotEmpty == true
        ? _HealthRules.formatShortDate(cached!.medicalRecords.first.visitDate)
        : (_HealthRules.formatShortDate(cached?.vitals?.date));

    if (cached != null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(
          ClTokens.marginCompact,
          0,
          ClTokens.marginCompact,
          ClTokens.bottomBarClearance,
        ),
        children: [
          ClBanner(
            variant: ClBannerVariant.warning,
            icon: Icons.wifi_off_rounded,
            title: 'Sin conexión',
            message: 'Ves lo último guardado, del $lastDate.',
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(healthProvider),
          ),
          const SizedBox(height: ClTokens.space4),
          _buildImportantWidgets(
            cached.healthInfo,
            cached.vitals,
            cached.vitalsHistory,
            false,
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ClTokens.marginCompact,
        0,
        ClTokens.marginCompact,
        ClTokens.bottomBarClearance,
      ),
      children: [
        ClBanner(
          variant: ClBannerVariant.warning,
          icon: Icons.wifi_off_rounded,
          title: 'Sin conexión',
          message: 'No pudimos actualizar tu información médica en este momento.',
          actionLabel: 'Reintentar',
          onAction: () => ref.invalidate(healthProvider),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 5.1 SALUD · RESUMEN & 5.2 DATOS GENERALES
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildHealthInfoTab(
    HealthInfo? info,
    bool canEdit,
    List<FamilyMember> familyMembers,
    VitalsData? vitals,
    List<VitalsData> vitalsHistory,
    List<MedicalRecord> records,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cl = context.clColors;
    final lastRecord = records.isNotEmpty ? records.first : null;

    // Calcular cuántos de los 4 signos principales salieron en rango
    final bpEval = _HealthRules.evaluateBloodPressure(vitals?.tensionArterial);
    final gluEval = _HealthRules.evaluateGlucose(vitals?.glucosa);
    final hrEval = _HealthRules.evaluateHeartRate(vitals?.frecuenciaCardiaca);
    final spo2Eval = _HealthRules.evaluateSpo2(vitals?.saturacionOxigeno);

    final evaluations = [bpEval, gluEval, hrEval, spo2Eval];
    final measured = evaluations.where((e) => e.hasData).toList();
    final inRangeCount = measured.where((e) => e.isInRange).length;

    final rawLastDate = lastRecord?.visitDate ?? vitals?.date;
    final shortLastDate = _HealthRules.formatShortDate(rawLastDate);
    final rawLoc = lastRecord?.locationName ?? vitals?.locationName;
    final cleanLoc = (rawLoc != null &&
            rawLoc.trim().isNotEmpty &&
            rawLoc.toLowerCase() != 'no especificada')
        ? ClFormatters.location(rawLoc)
        : 'Servicio médico';

    final lastVisitTitle = lastRecord != null || vitals?.date != null
        ? 'Última visita: $shortLastDate, $cleanLoc'
        : 'Sin visitas médicas registradas';

    final lastVisitSubtitle = measured.isNotEmpty
        ? '$inRangeCount de tus ${measured.length} signos salieron en rango.'
        : (lastRecord != null
            ? _HealthRules.cleanMedicalText(
                lastRecord.diagnosis?.isNotEmpty == true
                    ? lastRecord.diagnosis
                    : lastRecord.visitReason,
              )
            : 'Acércate a servicio médico en tu próxima visita al club.');

    return RefreshIndicator(
      color: cs.primary,
      backgroundColor: cs.surfaceContainerLow,
      onRefresh: () async {
        _isInit = false;
        ref.invalidate(healthProvider);
      },
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          ClTokens.marginCompact,
          0,
          ClTokens.marginCompact,
          ClTokens.bottomBarClearance + 24,
        ),
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Tarjeta de Última visita (5.1)
            ClCard(
              padding: EdgeInsets.zero,
              child: ClListItem(
                icon: Icons.medical_services_outlined,
                title: lastVisitTitle,
                subtitle: lastVisitSubtitle,
                showChevron: lastRecord != null,
                onTap: lastRecord != null
                    ? () => _showMedicalRecordDetails(context, lastRecord)
                    : null,
              ),
            ),
            const SizedBox(height: ClTokens.space4),

            // 2. Cuadrícula 2x2 de Signos Vitales con sparkline y estado (5.1)
            _buildImportantWidgets(info, vitals, vitalsHistory, canEdit),

            const SizedBox(height: ClTokens.space7),

            // 3. TU INFORMACIÓN · Datos generales (5.2)
            _buildAdditionalDetailsList(info, vitals, canEdit),

            const SizedBox(height: ClTokens.space6),

            // 4. CONTACTO DE EMERGENCIA (5.2)
            Text(
              'CONTACTO DE EMERGENCIA',
              style: context.clType.eyebrow.copyWith(color: cl.accent),
            ),
            const SizedBox(height: ClTokens.space3),
            _buildEmergencyContactCard(info, familyMembers, canEdit),

            const SizedBox(height: ClTokens.space5),

            // 5. Aviso informativo (5.2)
            const ClBanner(
              variant: ClBannerVariant.info,
              icon: Icons.info_outline_rounded,
              title: 'Para corregir un dato, acércate a servicio médico.',
            ),

            if (canEdit) ...[
              const SizedBox(height: ClTokens.space6),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saveHealthInfo,
                  child: const Text('Guardar cambios'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildEmergencyContactCard(
    HealthInfo? info,
    List<FamilyMember> familyMembers,
    bool canEdit,
  ) {
    final cs = Theme.of(context).colorScheme;
    if (canEdit) {
      return ClCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildContactTypeDropdown(canEdit, familyMembers),
            if (_selectedContactId == 'externo') ...[
              const SizedBox(height: 16),
              _buildSensitiveField(
                'Nombre del contacto externo',
                canEdit,
                controller: _emergencyNameCtrl,
                icon: Icons.person_outline,
              ),
            ],
            const SizedBox(height: 16),
            _buildSensitiveField(
              'Teléfono de emergencia',
              canEdit,
              controller: _emergencyPhoneCtrl,
              icon: Icons.phone_outlined,
              isPhone: true,
            ),
          ],
        ),
      );
    }

    final rawName = info?.emergencyContactName ?? _emergencyNameCtrl.text;
    final cleanName = ClFormatters.emptyOrValue(rawName, fallback: '');
    final rawPhone = info?.emergencyContactPhone ?? _emergencyPhoneCtrl.text;
    final maskedPhone = _HealthRules.formatMaskedPhone(rawPhone);

    String relationship = info?.emergencyContactRelationship?.trim() ?? '';
    if (relationship.isEmpty && cleanName.isNotEmpty) {
      final match = familyMembers
          .where((m) =>
              m.id.toString() == info?.emergencySocioId ||
              m.name.toLowerCase() == cleanName.toLowerCase())
          .firstOrNull;
      relationship = match?.relationship ?? 'Familiar';
    }
    if (relationship.isNotEmpty) {
      relationship = ClFormatters.activityName(relationship);
    }

    final subtitleParts = <String>[];
    if (relationship.isNotEmpty) subtitleParts.add(relationship);
    if (maskedPhone.isNotEmpty) subtitleParts.add(maskedPhone);

    final rawDigits = rawPhone.replaceAll(RegExp(r'\D'), '');

    return ClCard(
      padding: EdgeInsets.zero,
      child: ClListItem(
        icon: Icons.call_outlined,
        title: cleanName.isNotEmpty
            ? ClFormatters.memberName(cleanName)
            : 'Sin contacto registrado',
        subtitle: cleanName.isNotEmpty
            ? (subtitleParts.isNotEmpty ? subtitleParts.join(' · ') : 'Registrado')
            : 'Se registra en servicio médico',
        onTap: rawDigits.isNotEmpty
            ? () async {
                final uri = Uri.parse('tel:$rawDigits');
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri);
                }
              }
            : null,
      ),
    );
  }

  Widget _buildImportantWidgets(
    HealthInfo? info,
    VitalsData? vitals,
    List<VitalsData> vitalsHistory,
    bool canEdit,
  ) {
    final bpEval = _HealthRules.evaluateBloodPressure(vitals?.tensionArterial);
    final gluEval = _HealthRules.evaluateGlucose(vitals?.glucosa);
    final hrEval = _HealthRules.evaluateHeartRate(vitals?.frecuenciaCardiaca);
    final spo2Eval = _HealthRules.evaluateSpo2(vitals?.saturacionOxigeno);

    List<double> extractSeries(double? Function(VitalsData) fn) {
      final chronological = vitalsHistory.take(6).toList().reversed;
      final pts = <double>[];
      for (final v in chronological) {
        final val = fn(v);
        if (val != null && val > 0) pts.add(val);
      }
      return pts;
    }

    final bpSeries = extractSeries(
      (v) => _HealthRules.evaluateBloodPressure(v.tensionArterial).numericValue,
    );
    final gluSeries = extractSeries(
      (v) => _HealthRules.evaluateGlucose(v.glucosa).numericValue,
    );
    final hrSeries = extractSeries(
      (v) => _HealthRules.evaluateHeartRate(v.frecuenciaCardiaca).numericValue,
    );
    final spo2Series = extractSeries(
      (v) => _HealthRules.evaluateSpo2(v.saturacionOxigeno).numericValue,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canEdit) ...[
          ClCard(
            child: _buildSensitiveField(
              'Tipo de sangre',
              canEdit,
              controller: _bloodTypeCtrl,
              icon: Icons.bloodtype_outlined,
            ),
          ),
          const SizedBox(height: 16),
        ],
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildVitalCard(
                title: 'Tensión arterial',
                icon: Icons.favorite_border_rounded,
                eval: bpEval,
                unitBelowValue: true,
                sparklinePoints: bpSeries,
              ),
            ),
            const SizedBox(width: ClTokens.gutter),
            Expanded(
              child: _buildVitalCard(
                title: 'Glucosa',
                icon: Icons.water_drop_outlined,
                eval: gluEval,
                unitBelowValue: false,
                sparklinePoints: gluSeries,
              ),
            ),
          ],
        ),
        const SizedBox(height: ClTokens.gutter),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _buildVitalCard(
                title: 'Frec. cardiaca',
                icon: Icons.monitor_heart_outlined,
                eval: hrEval,
                unitBelowValue: false,
                sparklinePoints: hrSeries,
              ),
            ),
            const SizedBox(width: ClTokens.gutter),
            Expanded(
              child: _buildVitalCard(
                title: 'Saturación',
                icon: Icons.air_rounded,
                eval: spo2Eval,
                unitBelowValue: false,
                sparklinePoints: spo2Series,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildVitalCard({
    required String title,
    required IconData icon,
    required _VitalEvaluation eval,
    required bool unitBelowValue,
    required List<double> sparklinePoints,
  }) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cl = context.clColors;

    final dotColor = !eval.hasData
        ? cs.outlineVariant
        : (eval.isInRange ? cs.primary : cs.error);

    return ClCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: cs.onSurfaceVariant),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (!eval.hasData) ...[
            Text(
              'Sin registro',
              style: theme.textTheme.titleMedium?.copyWith(color: cs.onSurface),
            ),
            const SizedBox(height: 2),
            Text(
              'Se mide en servicio médico',
              style: theme.textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ] else if (unitBelowValue) ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                eval.displayValue,
                style: context.clType.dataLarge.copyWith(color: cs.onSurface),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              eval.unit,
              style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ] else ...[
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    eval.displayValue,
                    style: context.clType.dataLarge.copyWith(color: cs.onSurface),
                  ),
                  if (eval.unit.isNotEmpty) ...[
                    const SizedBox(width: 4),
                    Text(
                      eval.unit,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 18),
          ],
          const SizedBox(height: 10),
          SizedBox(
            height: 20,
            width: double.infinity,
            child: CustomPaint(
              painter: _MiniSparklinePainter(
                values: sparklinePoints.isNotEmpty
                    ? sparklinePoints
                    : (eval.numericValue != null ? [eval.numericValue!] : const []),
                lineColor: cl.brand,
                dotColor: dotColor,
              ),
            ),
          ),
          const SizedBox(height: 10),
          ClStatusBadge(
            label: eval.statusLabel,
            variant: eval.badgeVariant,
            icon: null, // En las tarjetas 2x2 de Resumen la etiqueta va limpia según 5.1
          ),
        ],
      ),
    );
  }

  Widget _buildAdditionalDetailsList(
    HealthInfo? info,
    VitalsData? vitals,
    bool canEdit,
  ) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cl = context.clColors;

    final bloodTypeVal = ClFormatters.emptyOrValue(
      info?.bloodType ?? _bloodTypeCtrl.text,
      fallback: 'Sin registro',
    );
    final allergiesVal = ClFormatters.emptyOrValue(
      info?.allergies ?? _allergiesCtrl.text,
      fallback: 'Sin alergias registradas',
    );
    final conditionsVal = ClFormatters.emptyOrValue(
      info?.conditions ?? _conditionsCtrl.text,
      fallback: 'Sin registro',
    );
    final medsVal = ClFormatters.emptyOrValue(
      info?.activeMedications ?? _activeMedicationsCtrl.text,
      fallback: 'Sin registro',
    );
    final weightHeightVal = _HealthRules.formatWeightHeight(
      vitals?.peso,
      vitals?.altura,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'TU INFORMACIÓN',
          style: context.clType.eyebrow.copyWith(color: cl.accent),
        ),
        const SizedBox(height: 2),
        Text(
          'Datos generales',
          style: theme.textTheme.headlineSmall?.copyWith(color: cs.onSurface),
        ),
        const SizedBox(height: ClTokens.space4),
        ClCard(
          padding: canEdit
              ? const EdgeInsets.all(20)
              : const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (canEdit) ...[
                _buildSensitiveField(
                  'Alergias',
                  canEdit,
                  controller: _allergiesCtrl,
                  icon: Icons.no_food_outlined,
                ),
                const SizedBox(height: 16),
                _buildSensitiveField(
                  'Padecimientos crónicos',
                  canEdit,
                  controller: _conditionsCtrl,
                  icon: Icons.sick_outlined,
                ),
                const SizedBox(height: 16),
                _buildSensitiveField(
                  'Medicamentos actuales',
                  canEdit,
                  controller: _activeMedicationsCtrl,
                  icon: Icons.medication_outlined,
                ),
                const SizedBox(height: 16),
                _buildSensitiveField(
                  'Antecedentes familiares',
                  canEdit,
                  controller: _familyHistoryCtrl,
                  icon: Icons.people_outline,
                ),
                const SizedBox(height: 16),
                _buildSensitiveField(
                  'Antecedentes quirúrgicos',
                  canEdit,
                  controller: _surgicalHistoryCtrl,
                  icon: Icons.local_hospital_outlined,
                ),
                const SizedBox(height: 16),
                _buildSensitiveField(
                  'Notas médicas generales',
                  canEdit,
                  controller: _medicalNotesCtrl,
                  icon: Icons.note_alt_outlined,
                ),
              ] else ...[
                _buildStackedGeneralDataItem('Tipo de sangre', bloodTypeVal),
                const Divider(height: 1),
                _buildStackedGeneralDataItem('Alergias', allergiesVal),
                const Divider(height: 1),
                _buildStackedGeneralDataItem('Padecimientos', conditionsVal),
                const Divider(height: 1),
                _buildStackedGeneralDataItem('Medicamentos actuales', medsVal),
                const Divider(height: 1),
                _buildStackedGeneralDataItem('Peso y altura', weightHeightVal),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Elemento apilado verticalmente como en la Pantalla 5.2 de Hoot:
  /// Etiqueta pequeña arriba (`bodySmall` en `onSurfaceVariant`) y valor abajo (`titleSmall`).
  Widget _buildStackedGeneralDataItem(String label, String value) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isEmpty = value.startsWith('Sin ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              color: isEmpty ? cs.onSurfaceVariant : cs.onSurface,
              fontWeight: isEmpty ? FontWeight.w500 : FontWeight.w700,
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
      items.add(
        DropdownMenuItem(
          value: member.id.toString(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(
                  Icons.person,
                  size: 20,
                  color: isMinor ? AppTheme.neutral400 : AppTheme.neutral500,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ClFormatters.memberName(member.name),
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
                          child: Text(
                            '${member.relationship ?? "Beneficiario"} (Menor de edad)',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.dangerColor,
                            ),
                          ),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            member.relationship ?? 'Beneficiario',
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppTheme.neutral400,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    items.add(
      const DropdownMenuItem(
        value: 'externo',
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              Icon(Icons.person_add_alt_1, size: 20, color: AppTheme.primaryColor),
              SizedBox(width: 10),
              Text(
                'Contacto Externo / Otro',
                style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
              ),
            ],
          ),
        ),
      ),
    );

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
          borderSide: BorderSide(color: AppTheme.neutral200.withValues(alpha: 0.6)),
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
      onChanged: canEdit
          ? (val) {
              if (val == null) return;
              if (val != 'externo') {
                final match =
                    familyMembers.where((m) => m.id.toString() == val).firstOrNull;
                if (match != null) {
                  if (match.age != null && match.age! < 18) {
                    ToastAlerts.showError(
                      context,
                      'No puedes seleccionar a un beneficiario menor de 18 años como contacto de emergencia.',
                    );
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

  Widget _buildSensitiveField(
    String label,
    bool canEdit, {
    required TextEditingController controller,
    IconData? icon,
    bool isPhone = false,
  }) {
    return TextFormField(
      controller: controller,
      readOnly: !canEdit,
      keyboardType: isPhone ? TextInputType.number : null,
      inputFormatters: isPhone ? [PhoneInputFormatter()] : null,
      style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(fontSize: 13),
        prefixIcon:
            icon != null ? Icon(icon, size: 20, color: AppTheme.neutral400) : null,
        filled: true,
        fillColor: Theme.of(context).colorScheme.surface,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: AppTheme.neutral200.withValues(alpha: 0.6)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 5.3 PESTAÑA CONSULTAS & 5.4 DETALLE DE CONSULTA
  // ───────────────────────────────────────────────────────────────────────────
  List<T> _filterByPeriod<T>(
    List<T> items,
    String periodKey,
    DateTime? Function(T) getDate,
  ) {
    final days = switch (periodKey) {
      '1m' => 31,
      '3m' => 92,
      '6m' => 184,
      '1y' => 366,
      _ => 366,
    };

    // Referencia respecto a la fecha más reciente del historial o el día actual
    DateTime anchor = DateTime.now();
    for (final it in items) {
      final d = getDate(it);
      if (d != null) {
        if (d.isAfter(anchor)) anchor = d;
        break;
      }
    }
    final cutoff = anchor.subtract(Duration(days: days));
    final filtered = items.where((it) {
      final d = getDate(it);
      if (d == null) return false;
      return !d.isBefore(cutoff);
    }).toList();

    // Si en el periodo corto no hay registros pero el socio sí tiene historial,
    // ampliar al historial más reciente respecto a su última visita para no dejar vacía la vista
    if (filtered.isEmpty && items.isNotEmpty) {
      DateTime? latestRecordDate;
      for (final it in items) {
        final d = getDate(it);
        if (d != null) {
          latestRecordDate = d;
          break;
        }
      }
      if (latestRecordDate != null) {
        final relativeCutoff = latestRecordDate.subtract(Duration(days: days));
        final relativeFiltered = items.where((it) {
          final d = getDate(it);
          return d != null && !d.isBefore(relativeCutoff);
        }).toList();
        if (relativeFiltered.isNotEmpty) return relativeFiltered;
      }
      return items.take(15).toList();
    }
    return filtered;
  }

  Widget _buildPeriodChips({
    required String selectedPeriod,
    required ValueChanged<String> onSelected,
  }) {
    const options = [
      ('1m', '1 mes'),
      ('3m', '3 meses'),
      ('6m', '6 meses'),
      ('1y', '1 año'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
      child: Row(
        children: options.map((opt) {
          return Padding(
            padding: const EdgeInsets.only(right: ClTokens.space3),
            child: ClFilterChip(
              label: opt.$2,
              selected: selectedPeriod == opt.$1,
              onTap: () => onSelected(opt.$1),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildMedicalRecordsTab(List<MedicalRecord> records, HealthInfo? healthInfo) {
    final cl = context.clColors;
    final filtered = _filterByPeriod<MedicalRecord>(
      records,
      _consultasPeriod,
      (r) => _HealthRules.parseDate(r.visitDate),
    );

    // Agrupar consultas por Mes (ej. OCTUBRE, SEPTIEMBRE) como en 5.3
    final grouped = <String, List<MedicalRecord>>{};
    for (final rec in filtered) {
      final dt = _HealthRules.parseDate(rec.visitDate);
      final key = dt != null ? _HealthRules.monthHeader(dt) : 'RECIENTES';
      grouped.putIfAbsent(key, () => []).add(rec);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        0,
        0,
        0,
        ClTokens.bottomBarClearance + 24,
      ),
      children: [
        _buildPeriodChips(
          selectedPeriod: _consultasPeriod,
          onSelected: (val) => setState(() => _consultasPeriod = val),
        ),
        const SizedBox(height: ClTokens.space4),
        if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
            child: _buildEmptyState('Aún no tienes consultas registradas.'),
          )
        else
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (healthInfo?.inbodyUrl != null &&
                    healthInfo!.inbodyUrl!.trim().isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: ClTokens.space4),
                    child: ClCard(
                      padding: EdgeInsets.zero,
                      child: ClListItem(
                        icon: Icons.assessment_outlined,
                        title: 'Composición corporal',
                        subtitle: 'Estudio · InBody',
                        trailing: const ClStatusBadge(
                          label: 'Nuevo',
                          variant: ClBadgeVariant.brand,
                          icon: null,
                        ),
                        onTap: () async {
                          final uri = Uri.tryParse(healthInfo.inbodyUrl!.trim());
                          if (uri != null && await canLaunchUrl(uri)) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        },
                      ),
                    ),
                  ),
                ],
                for (final entry in grouped.entries) ...[
                  Padding(
                    padding: const EdgeInsets.only(
                      top: ClTokens.space3,
                      bottom: ClTokens.space3,
                    ),
                    child: Text(
                      entry.key,
                      style: context.clType.eyebrow.copyWith(color: cl.accent),
                    ),
                  ),
                  for (final record in entry.value)
                    _buildMedicalRecordCard(record),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMedicalRecordCard(MedicalRecord record) {
    final rawTitle = (record.diagnosis != null && record.diagnosis!.trim().isNotEmpty)
        ? record.diagnosis!
        : ((record.visitReason != null && record.visitReason!.trim().isNotEmpty)
            ? record.visitReason!
            : 'Consulta de rutina');

    final isInBody = rawTitle.toLowerCase().contains('in body') ||
        rawTitle.toLowerCase().contains('inbody') ||
        rawTitle.toLowerCase().contains('composición corporal');

    final mainTitle = isInBody
        ? 'Composición corporal'
        : _HealthRules.cleanMedicalText(rawTitle);

    final shortDate = _HealthRules.formatShortDate(record.visitDate);
    final locClean = (record.locationName != null &&
            record.locationName!.trim().isNotEmpty &&
            record.locationName!.toLowerCase() != 'no especificada')
        ? ClFormatters.location(record.locationName)
        : 'Servicio médico';
    final docClean = isInBody
        ? 'InBody'
        : _HealthRules.formatDoctorName(record.medicalPersonnel);

    final subtitleParts = <String>[shortDate, locClean];
    if (docClean.isNotEmpty) subtitleParts.add(docClean);

    return Padding(
      padding: const EdgeInsets.only(bottom: ClTokens.space4),
      child: ClCard(
        padding: EdgeInsets.zero,
        child: ClListItem(
          icon: isInBody
              ? Icons.assessment_outlined
              : Icons.medical_services_outlined,
          title: mainTitle,
          subtitle: subtitleParts.join(' · '),
          trailing: isInBody
              ? const ClStatusBadge(
                  label: 'Nuevo',
                  variant: ClBadgeVariant.brand,
                  icon: null,
                )
              : null,
          showChevron: !isInBody,
          onTap: () => _showMedicalRecordDetails(context, record),
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 5.4 DETALLE DE CONSULTA
  // ───────────────────────────────────────────────────────────────────────────
  void _showMedicalRecordDetails(BuildContext context, MedicalRecord record) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final cl = context.clColors;

    final rawTitle = (record.diagnosis != null && record.diagnosis!.trim().isNotEmpty)
        ? record.diagnosis!
        : ((record.visitReason != null && record.visitReason!.trim().isNotEmpty)
            ? record.visitReason!
            : 'Consulta de rutina');
    final mainTitle = _HealthRules.cleanMedicalText(rawTitle);

    final shortDate = _HealthRules.formatShortDate(record.visitDate).toUpperCase();
    final locClean = (record.locationName != null &&
            record.locationName!.trim().isNotEmpty &&
            record.locationName!.toLowerCase() != 'no especificada')
        ? 'SERVICIO MÉDICO ${ClFormatters.location(record.locationName).toUpperCase()}'
        : 'SERVICIO MÉDICO';

    final docClean = _HealthRules.formatDoctorName(record.medicalPersonnel);
    final attendedBy =
        docClean.isNotEmpty ? 'Atendió: $docClean' : 'Atendió: Servicio médico';

    // Extraer los signos de la pantalla 5.4: Tensión arterial, Glucosa, Temperatura, IMC
    final v = record.vitals ?? const <String, dynamic>{};
    String? bpStr;
    if (v['tension_arterial'] != null &&
        v['tension_arterial'].toString().trim().isNotEmpty) {
      bpStr = v['tension_arterial'].toString().trim();
    } else if (v['ta_sistolica'] != null &&
        v['ta_diastolica'] != null &&
        v['ta_sistolica'].toString().isNotEmpty &&
        v['ta_diastolica'].toString().isNotEmpty) {
      bpStr = '${v['ta_sistolica']}/${v['ta_diastolica']}';
    } else if (v['ta_sistolica'] != null &&
        v['ta_sistolica'].toString().isNotEmpty) {
      bpStr = v['ta_sistolica'].toString();
    }

    final bpEval = _HealthRules.evaluateBloodPressure(bpStr);
    final gluEval = _HealthRules.evaluateGlucose(v['glucosa']);
    final tempEval = _HealthRules.evaluateTemperature(v['temperatura']);
    final imcEval = _HealthRules.evaluateImc(
      v['imc'],
      peso: v['peso'],
      talla: v['talla'],
    );
    final hrEval = _HealthRules.evaluateHeartRate(v['fc']);
    final spo2Eval = _HealthRules.evaluateSpo2(v['saturacion_o2']);

    // Si en la consulta no se midió Glucosa ni IMC pero sí FC o Saturación O2 (común en monitoreo de signos),
    // mostrar los signos que sí se registraron en la cuadrícula 2x2 para que no salgan cajas vacías
    final secondTileLabel = gluEval.hasData
        ? 'Glucosa'
        : (hrEval.hasData ? 'Frec. cardiaca' : 'Glucosa');
    final secondTileEval = gluEval.hasData
        ? gluEval
        : (hrEval.hasData ? hrEval : gluEval);

    final fourthTileLabel = imcEval.hasData
        ? 'IMC'
        : (spo2Eval.hasData ? 'Saturación' : 'IMC');
    final fourthTileEval = imcEval.hasData
        ? imcEval
        : (spo2Eval.hasData ? spo2Eval : imcEval);

    final rawNotes = (record.treatmentPlan != null &&
            record.treatmentPlan!.trim().isNotEmpty)
        ? record.treatmentPlan!.trim()
        : ((record.notasEnfermeria != null && record.notasEnfermeria!.trim().isNotEmpty)
            ? record.notasEnfermeria!.trim()
            : ((record.exploracionFisica != null &&
                    record.exploracionFisica!.trim().isNotEmpty)
                ? record.exploracionFisica!.trim()
                : ''));

    final indicaciones = rawNotes.isNotEmpty
        ? _HealthRules.cleanMedicalText(rawNotes)
        : 'Continúa con tus hábitos saludables y acude a tu próxima revisión preventiva.';

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (ctx) => Scaffold(
          backgroundColor: Colors.transparent,
          body: ClBackdrop(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const ClDetailTopBar(title: 'Consulta'),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(
                      ClTokens.marginCompact,
                      ClTokens.space3,
                      ClTokens.marginCompact,
                      ClTokens.bottomBarClearance,
                    ),
                    children: [
                      Text(
                        '$shortDate · $locClean',
                        style: ctx.clType.eyebrow.copyWith(color: cl.accent),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        mainTitle,
                        style: theme.textTheme.headlineLarge?.copyWith(
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        attendedBy,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: ClTokens.space6),

                      // Cuadrícula 2x2 de signos vitales de la consulta (5.4)
                      Row(
                        children: [
                          Expanded(
                            child: _buildConsultationVitalTile(
                              ctx,
                              label: 'Tensión arterial',
                              eval: bpEval,
                            ),
                          ),
                          const SizedBox(width: ClTokens.gutter),
                          Expanded(
                            child: _buildConsultationVitalTile(
                              ctx,
                              label: secondTileLabel,
                              eval: secondTileEval,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: ClTokens.gutter),
                      Row(
                        children: [
                          Expanded(
                            child: _buildConsultationVitalTile(
                              ctx,
                              label: 'Temperatura',
                              eval: tempEval,
                            ),
                          ),
                          const SizedBox(width: ClTokens.gutter),
                          Expanded(
                            child: _buildConsultationVitalTile(
                              ctx,
                              label: fourthTileLabel,
                              eval: fourthTileEval,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: ClTokens.space5),

                      // Aviso práctico de Indicaciones (5.4)
                      ClBanner(
                        variant: ClBannerVariant.practical,
                        icon: Icons.assignment_outlined,
                        title: 'Indicaciones',
                        message: indicaciones,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildConsultationVitalTile(
    BuildContext context, {
    required String label,
    required _VitalEvaluation eval,
  }) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    return ClCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              eval.displayValue,
              style: context.clType.dataLarge.copyWith(color: cs.onSurface),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            eval.hasData
                ? (eval.unit.isNotEmpty ? eval.unit : 'kg/m²')
                : 'No medida en esta visita',
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          ClStatusBadge(
            label: eval.statusLabel,
            variant: eval.badgeVariant,
            icon: null,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(String message) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return ClCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.medical_services_outlined, size: 36, color: cs.onSurfaceVariant),
          const SizedBox(height: 12),
          Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // 5.5 EVOLUCIÓN & 5.6 EVOLUCIÓN · UNA SOLA CONSULTA
  // ───────────────────────────────────────────────────────────────────────────
  Widget _buildChartsTab(List<VitalsData> history, List<MedicalRecord> records) {
    final bpPoints = history
        .where((v) => _HealthRules.evaluateBloodPressure(v.tensionArterial).hasData)
        .toList();

    // Pantalla 5.6: Si solo hay una consulta (o menos de 2 tomas)
    if (bpPoints.length <= 1 && history.length <= 1) {
      return _buildSingleConsultationEvolution(
        context,
        singleVital: history.isNotEmpty ? history.first : null,
        lastRecord: records.isNotEmpty ? records.first : null,
      );
    }

    final filteredHistory = _filterByPeriod<VitalsData>(
      history,
      _evolucionPeriod,
      (v) => _HealthRules.parseDate(v.date),
    );

    final effectiveHistory =
        filteredHistory.length >= 2 ? filteredHistory : history.take(5).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        0,
        0,
        0,
        ClTokens.bottomBarClearance + 24,
      ),
      children: [
        _buildPeriodChips(
          selectedPeriod: _evolucionPeriod,
          onSelected: (val) => setState(() => _evolucionPeriod = val),
        ),
        const SizedBox(height: ClTokens.space4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: ClTokens.marginCompact),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Tarjeta principal de evolución de Tensión arterial (5.5)
              _buildPrimaryBloodPressureEvolutionCard(context, effectiveHistory),
              const SizedBox(height: ClTokens.space4),

              // Tarjetas compactas para Glucosa, Frec. cardiaca y Saturación (5.5)
              _buildSecondaryEvolutionCard(
                context,
                title: 'Glucosa',
                history: effectiveHistory,
                evaluator: (v) => _HealthRules.evaluateGlucose(v.glucosa),
                outOfRangeNote: 'Servicio médico pidió repetirla en ayunas.',
                inRangeNote: 'En rango en tus últimas tomas registradas.',
              ),
              const SizedBox(height: ClTokens.space4),
              _buildSecondaryEvolutionCard(
                context,
                title: 'Frec. cardiaca',
                history: effectiveHistory,
                evaluator: (v) => _HealthRules.evaluateHeartRate(v.frecuenciaCardiaca),
                outOfRangeNote: 'Revisa tu evolución en tu próxima visita médica.',
                inRangeNote: 'Pulso estable en tus visitas recientes.',
              ),
              const SizedBox(height: ClTokens.space4),
              _buildSecondaryEvolutionCard(
                context,
                title: 'Saturación',
                history: effectiveHistory,
                evaluator: (v) => _HealthRules.evaluateSpo2(v.saturacionOxigeno),
                outOfRangeNote: 'Acércate a servicio médico para valoración.',
                inRangeNote: 'Oxigenación dentro de parámetros normales.',
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Pantalla 5.5: Tarjeta principal de Tensión arterial con banda de rango,
  /// fechas con unidad debajo ("6 oct / Glaciar") y barra de actividad ("Toma médica | Clases en el club").
  Widget _buildPrimaryBloodPressureEvolutionCard(
    BuildContext context,
    List<VitalsData> history,
  ) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;

    final withBp = history
        .where((v) => _HealthRules.evaluateBloodPressure(v.tensionArterial).hasData)
        .take(5)
        .toList();

    final latest = withBp.isNotEmpty ? withBp.first : (history.isNotEmpty ? history.first : null);
    final latestEval = _HealthRules.evaluateBloodPressure(latest?.tensionArterial);

    final chronological = withBp.reversed.toList();
    int inRangeCount = 0;
    for (final item in chronological) {
      if (_HealthRules.evaluateBloodPressure(item.tensionArterial).isInRange) {
        inRangeCount++;
      }
    }

    String narrative;
    if (chronological.isEmpty) {
      narrative = 'Se registrará en tus próximas visitas a servicio médico.';
    } else if (inRangeCount == chronological.length) {
      narrative = chronological.length == 5
          ? 'En rango en tus últimas cinco visitas'
          : 'En rango en tus últimas ${chronological.length} visitas';
    } else {
      narrative =
          '$inRangeCount de tus últimas ${chronological.length} visitas salieron en rango';
    }

    final spots = <FlSpot>[];
    for (int i = 0; i < chronological.length; i++) {
      final val =
          _HealthRules.evaluateBloodPressure(chronological[i].tensionArterial).numericValue;
      if (val != null) {
        spots.add(FlSpot(i.toDouble(), val));
      }
    }

    return ClCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tensión arterial',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        latestEval.displayValue,
                        style: context.clType.dataLarge.copyWith(color: cs.onSurface),
                      ),
                      if (latestEval.hasData) ...[
                        const SizedBox(width: 6),
                        Text(
                          latestEval.unit,
                          style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              ClStatusBadge(
                label: latestEval.statusLabel,
                variant: latestEval.badgeVariant,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            narrative,
            style: tt.titleSmall?.copyWith(color: cs.onSurface),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              latestEval.rangeDescription,
              style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 8),
          if (spots.isNotEmpty) ...[
            SizedBox(
              height: 92,
              child: Stack(
                children: [
                  Positioned.fill(
                    top: 14,
                    bottom: 18,
                    child: Container(
                      decoration: BoxDecoration(
                        color: cl.accentContainer.withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                  LineChart(
                    LineChartData(
                      minY: 70,
                      maxY: 165,
                      gridData: const FlGridData(show: false),
                      titlesData: const FlTitlesData(show: false),
                      borderData: FlBorderData(show: false),
                      lineTouchData: const LineTouchData(enabled: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: spots,
                          isCurved: true,
                          color: cl.brand,
                          barWidth: 2.5,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            show: true,
                            getDotPainter: (spot, percent, barData, index) {
                              final isLast = index == spots.length - 1;
                              return FlDotCirclePainter(
                                radius: isLast ? 5 : 3.5,
                                color: isLast ? cl.brand : cs.surfaceContainerLow,
                                strokeWidth: 2,
                                strokeColor: cl.brand,
                              );
                            },
                          ),
                          belowBarData: BarAreaData(show: false),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: chronological.map((v) {
                final dStr = _HealthRules.formatShortDate(v.date);
                final loc = (v.locationName != null &&
                        v.locationName!.trim().isNotEmpty &&
                        v.locationName!.toLowerCase() != 'no especificada')
                    ? ClFormatters.location(v.locationName)
                    : 'Club';
                return Expanded(
                  child: Column(
                    children: [
                      Text(
                        dStr,
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontSize: 10,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                      ),
                      Text(
                        loc,
                        style: tt.labelSmall?.copyWith(
                          color: cs.onSurfaceVariant,
                          fontSize: 10,
                          fontWeight: FontWeight.w400,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ],
          const SizedBox(height: 14),
          // Ticks de clases en el club
          SizedBox(
            height: 10,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: List.generate(22, (i) {
                final active = i % 3 != 0;
                return Container(
                  width: 1.5,
                  height: active ? 8 : 5,
                  decoration: BoxDecoration(
                    color: active
                        ? cl.brand.withValues(alpha: 0.7)
                        : cs.outlineVariant,
                    borderRadius: BorderRadius.circular(1),
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: cl.brand,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                'Toma médica',
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(width: 16),
              Container(
                width: 2,
                height: 10,
                color: cl.brand,
              ),
              const SizedBox(width: 6),
              Text(
                'Clases en el club',
                style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Tarjeta secundaria de Evolución (ej. Glucosa en la parte inferior de 5.5).
  Widget _buildSecondaryEvolutionCard(
    BuildContext context, {
    required String title,
    required List<VitalsData> history,
    required _VitalEvaluation Function(VitalsData) evaluator,
    required String outOfRangeNote,
    required String inRangeNote,
  }) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;

    final validItems = history.where((v) => evaluator(v).hasData).take(6).toList();
    final latestEval = validItems.isNotEmpty
        ? evaluator(validItems.first)
        : const _VitalEvaluation(
            displayValue: 'Sin registro',
            unit: '',
            hasData: false,
            isInRange: true,
            statusLabel: 'Sin registro',
            badgeVariant: ClBadgeVariant.neutral,
            rangeDescription: '',
          );

    final series = validItems.reversed
        .map((v) => evaluator(v).numericValue)
        .whereType<double>()
        .toList();

    final dotColor = !latestEval.hasData
        ? cs.outlineVariant
        : (latestEval.isInRange ? cs.primary : cs.error);

    return ClCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          latestEval.displayValue,
                          style: context.clType.dataMedium.copyWith(
                            color: cs.onSurface,
                          ),
                        ),
                        if (latestEval.hasData && latestEval.unit.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Text(
                            latestEval.unit,
                            style: tt.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                    ClStatusBadge(
                      label: latestEval.statusLabel,
                      variant: latestEval.badgeVariant,
                      icon: null,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 84,
                height: 24,
                child: CustomPaint(
                  painter: _MiniSparklinePainter(
                    values: series,
                    lineColor: cl.brand,
                    dotColor: dotColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            !latestEval.hasData
                ? 'Se registra en tu próxima visita a servicio médico.'
                : (latestEval.isInRange ? inRangeNote : outOfRangeNote),
            style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  /// Pantalla 5.6: Evolución cuando solo hay una consulta.
  Widget _buildSingleConsultationEvolution(
    BuildContext context, {
    VitalsData? singleVital,
    MedicalRecord? lastRecord,
  }) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final cl = context.clColors;

    final bpEval = _HealthRules.evaluateBloodPressure(singleVital?.tensionArterial);
    final shortDate =
        _HealthRules.formatShortDate(lastRecord?.visitDate ?? singleVital?.date);
    final rawLoc = lastRecord?.locationName ?? singleVital?.locationName;
    final locClean = (rawLoc != null &&
            rawLoc.trim().isNotEmpty &&
            rawLoc.toLowerCase() != 'no especificada')
        ? ClFormatters.location(rawLoc)
        : 'Glaciar';

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        ClTokens.marginCompact,
        0,
        ClTokens.marginCompact,
        ClTokens.bottomBarClearance + 24,
      ),
      children: [
        ClCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tu primera toma · $shortDate · $locClean',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    bpEval.hasData ? bpEval.displayValue : '120/80',
                    style: context.clType.dataLarge.copyWith(color: cs.onSurface),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'mmHg',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              // Línea punteada entre la primera toma y "Tu próxima visita" (5.6)
              SizedBox(
                height: 44,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: cl.brand,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Expanded(
                          child: CustomPaint(
                            size: const Size(double.infinity, 2),
                            painter: _DashedConnectorPainter(
                              color: cs.outlineVariant,
                            ),
                          ),
                        ),
                        Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: cl.brand,
                              width: 1.8,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          shortDate,
                          style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                        Text(
                          'Tu próxima visita',
                          style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                'Con tu siguiente toma vas a ver cómo cambias.',
                style: tt.titleSmall?.copyWith(color: cs.onSurface),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: ClTokens.buttonHeightCompact,
                child: OutlinedButton(
                  onPressed: () {
                    if (lastRecord != null) {
                      _showMedicalRecordDetails(context, lastRecord);
                    } else {
                      _tabController.animateTo(1);
                    }
                  },
                  child: const Text('Ver tu última consulta'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: ClTokens.space4),
        ClCard(
          padding: EdgeInsets.zero,
          child: ClListItem(
            icon: Icons.location_on_outlined,
            title: 'Servicio médico $locClean',
            subtitle: 'Horario y ubicación',
            showChevron: true,
            onTap: () => _showClinicInfoSheet(context, locClean),
          ),
        ),
      ],
    );
  }

  void _showClinicInfoSheet(BuildContext context, String unitName) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(
          ClTokens.space7,
          ClTokens.space4,
          ClTokens.space7,
          ClTokens.space8,
        ),
        decoration: BoxDecoration(
          color: cs.surfaceContainerLow,
          borderRadius: const BorderRadius.vertical(
            top: Radius.circular(ClTokens.radiusExtraLarge),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 32,
                  height: 4,
                  decoration: BoxDecoration(
                    color: cs.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: ClTokens.space6),
              Text(
                'Servicio médico $unitName',
                style: tt.headlineSmall?.copyWith(color: cs.onSurface),
              ),
              const SizedBox(height: ClTokens.space3),
              Text(
                'Atención médica preventiva, toma de signos vitales y primeros auxilios durante todo el horario de operación de tu unidad.',
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: ClTokens.space6),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Entendido'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// PAINTERS Y ELEMENTOS VISUALES DEL MÓDULO DE SALUD
// =============================================================================

class _HealthHeroPhotoBackground extends StatelessWidget {
  const _HealthHeroPhotoBackground();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF3B281B),
            Color(0xFF5A3D28),
            Color(0xFF1F2F28),
          ],
          stops: [0.0, 0.52, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Luz cálida central tipo bienestar / meditación (como en 5.1 de Hoot)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0.0, -0.15),
                radius: 0.85,
                colors: [
                  const Color(0xFFD9A760).withValues(alpha: 0.35),
                  Colors.transparent,
                ],
              ),
            ),
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: Icon(
                Icons.self_improvement_rounded,
                size: 132,
                color: Colors.black.withValues(alpha: 0.24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniSparklinePainter extends CustomPainter {
  final List<double> values;
  final Color lineColor;
  final Color dotColor;

  const _MiniSparklinePainter({
    required this.values,
    required this.lineColor,
    required this.dotColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final pts = values.length >= 2
        ? values
        : (values.length == 1
            ? [values.first * 0.98, values.first * 1.01, values.first]
            : [1.0, 1.0]);

    double minV = pts.first;
    double maxV = pts.first;
    for (final v in pts) {
      if (v < minV) minV = v;
      if (v > maxV) maxV = v;
    }
    final span = (maxV - minV).abs() < 0.001 ? 1.0 : (maxV - minV);

    final rightPad = 6.0;
    final usableW = (size.width - rightPad).clamp(10.0, size.width);
    final topPad = 4.0;
    final usableH = (size.height - topPad * 2).clamp(4.0, size.height);

    final offsets = <Offset>[];
    for (int i = 0; i < pts.length; i++) {
      final t = pts.length == 1 ? 1.0 : i / (pts.length - 1);
      final x = t * usableW;
      final norm = (pts[i] - minV) / span;
      final y = topPad + usableH * (1.0 - norm);
      offsets.add(Offset(x, y));
    }

    final path = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      path.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    final strokePaint = Paint()
      ..color = values.isEmpty ? lineColor.withValues(alpha: 0.35) : lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(path, strokePaint);

    if (values.isNotEmpty) {
      final last = offsets.last;
      final dotPaint = Paint()
        ..color = dotColor
        ..style = PaintingStyle.fill;
      canvas.drawCircle(last, 3.8, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _MiniSparklinePainter oldDelegate) {
    return oldDelegate.values != values ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.dotColor != dotColor;
  }
}

class _DashedConnectorPainter extends CustomPainter {
  final Color color;

  const _DashedConnectorPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round;

    const dashWidth = 4.0;
    const dashSpace = 4.0;
    double startX = 6.0;
    final y = size.height / 2;
    while (startX < size.width - 6.0) {
      canvas.drawLine(
        Offset(startX, y),
        Offset((startX + dashWidth).clamp(0.0, size.width - 6.0), y),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedConnectorPainter oldDelegate) {
    return oldDelegate.color != color;
  }
}
