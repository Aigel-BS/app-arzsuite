import 'dart:convert';
import 'lib/features/profile/views/health_view.dart';

void main() {
  String jsonStr = '''{
    "success": true,
    "data": {
      "can_edit_medical_data": false,
      "health_info": null,
      "vitals": {
        "date": "11-06-2026",
        "temperatura": "36.00",
        "saturacion_oxigeno": 98,
        "tension_arterial": "120/80"
      },
      "medical_records": [],
      "family_members": []
    }
  }''';

  final map = jsonDecode(jsonStr);
  final healthData = HealthData.fromJson(map['data']);
  print('Vitals: \${healthData.vitals?.tensionArterial}');
}
