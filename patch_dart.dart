import 'dart:io';

void main() {
  var file = File('lib/features/profile/views/health_view.dart');
  var content = file.readAsStringSync();
  
  var vitalsClass = '''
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

''';

  content = content.replaceFirst('class HealthData {', vitalsClass + 'class HealthData {\n  final VitalsData? vitals;');
  
  content = content.replaceFirst('this.canEditMedicalData = false,', 'this.canEditMedicalData = false,\n    this.vitals,');
  
  content = content.replaceFirst('canEditMedicalData: json[\'can_edit_medical_data\'] == true,', 'canEditMedicalData: json[\'can_edit_medical_data\'] == true,\n      vitals: json[\'vitals\'] != null ? VitalsData.fromJson(json[\'vitals\']) : null,');

  file.writeAsStringSync(content);
}
