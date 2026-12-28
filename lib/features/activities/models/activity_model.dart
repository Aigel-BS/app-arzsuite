// ignore_for_file: invalid_annotation_target

import 'package:freezed_annotation/freezed_annotation.dart';

part 'activity_model.freezed.dart';
part 'activity_model.g.dart';

/// Convierte listas mixtas de int/string a `List<int>` (PHP puede devolver IDs como strings)
List<int> _parseIntList(dynamic json) {
  if (json == null) return [];
  return (json as List)
      .map((e) => int.tryParse(e.toString()) ?? 0)
      .where((e) => e != 0)
      .toList();
}

/// Convierte `lugares_por_fecha` (que PHP puede enviar como `{}` Map o `[]` List vacía)
/// a `Map<String, List<String>>` para conocer exactamente qué lugares están ocupados en cada fecha.
Map<String, List<String>> _parseLugaresPorFecha(dynamic json) {
  if (json is! Map) return const {};
  final result = <String, List<String>>{};
  json.forEach((key, value) {
    if (value is List) {
      result[key.toString()] =
          value.map((e) => e.toString()).where((s) => s.isNotEmpty).toList();
    }
  });
  return result;
}

@freezed
class ActivityModel with _$ActivityModel {
  const factory ActivityModel({
    required int id,
    @JsonKey(name: 'club_id') required int clubId,
    @JsonKey(name: 'club_name') String? clubName,
    @JsonKey(name: 'acceso_clubes') List<String>? accesoClubes,
    required String nombre,
    String? descripcion,
    String? icono,
    String? color,
    String? tipo,
    @JsonKey(name: 'banner_url') String? bannerUrl,
    @JsonKey(name: 'tiene_costo') required bool tieneCosto,
    double? monto,
    @Default([]) List<ActivityPlanModel> planes,
    @JsonKey(name: 'fecha_fin') String? fechaFin,
    @Default([]) List<ActivityGroupModel> grupos,
  }) = _ActivityModel;

  factory ActivityModel.fromJson(Map<String, dynamic> json) => _$ActivityModelFromJson(json);
}

@freezed
class ActivityPlanModel with _$ActivityPlanModel {
  const factory ActivityPlanModel({
    required int id,
    required String nombre,
    String? descripcion,
    @JsonKey(name: 'num_clases') int? numClases,
    @JsonKey(name: 'vigencia_dias') int? vigenciaDias,
    required double monto,
    @Default(0) int orden,
  }) = _ActivityPlanModel;

  factory ActivityPlanModel.fromJson(Map<String, dynamic> json) =>
      _$ActivityPlanModelFromJson(json);
}

@freezed
class ActivityGroupModel with _$ActivityGroupModel {
  const factory ActivityGroupModel({
    required int id,
    required String nombre,
    String? descripcion,
    @JsonKey(name: 'edad_min') int? edadMin,
    @JsonKey(name: 'edad_max') int? edadMax,
    @JsonKey(name: 'cupo_disponible') int? cupoDisponible,
    @JsonKey(name: 'tiene_cupo') required bool tieneCupo,
    @JsonKey(name: 'requiere_seleccion_lugares') @Default(false) bool requiereSeleccionLugares,
    @Default([]) List<ActivityTeamModel> equipos,
  }) = _ActivityGroupModel;

  factory ActivityGroupModel.fromJson(Map<String, dynamic> json) => _$ActivityGroupModelFromJson(json);
}

@freezed
class ActivityTeamModel with _$ActivityTeamModel {
  const factory ActivityTeamModel({
    required int id,
    required String nombre,
    String? color,
    @JsonKey(name: 'lugares_ocupados') @Default([]) List<String> lugaresOcupados,
    @Default([]) List<ActivityScheduleModel> horarios,
  }) = _ActivityTeamModel;

  factory ActivityTeamModel.fromJson(Map<String, dynamic> json) => _$ActivityTeamModelFromJson(json);
}

@freezed
class ActivityAreaPlanoPositionModel with _$ActivityAreaPlanoPositionModel {
  const factory ActivityAreaPlanoPositionModel({
    @JsonKey(name: 'fila_index') required int filaIndex,
    @JsonKey(name: 'columna_index') required int columnaIndex,
    required String etiqueta,
    required String tipo,
    @JsonKey(name: 'is_active') required bool isActive,
  }) = _ActivityAreaPlanoPositionModel;

  factory ActivityAreaPlanoPositionModel.fromJson(Map<String, dynamic> json) =>
      _$ActivityAreaPlanoPositionModelFromJson(json);
}

@freezed
class ActivityAreaPlanoModel with _$ActivityAreaPlanoModel {
  const factory ActivityAreaPlanoModel({
    required int filas,
    required int columnas,
    @Default([]) List<ActivityAreaPlanoPositionModel> posiciones,
  }) = _ActivityAreaPlanoModel;

  factory ActivityAreaPlanoModel.fromJson(Map<String, dynamic> json) =>
      _$ActivityAreaPlanoModelFromJson(json);
}

@freezed
class ActivityScheduleModel with _$ActivityScheduleModel {
  const factory ActivityScheduleModel({
    required int id,
    @JsonKey(name: 'dia_semana') required int diaSemana,
    @JsonKey(name: 'hora_inicio') required String horaInicio,
    @JsonKey(name: 'hora_fin') required String horaFin,
    String? lugar,
    @JsonKey(name: 'area_name') String? areaName,
    @JsonKey(name: 'profesor_name') String? profesorName,
    @JsonKey(name: 'cupo_disponible') int? cupoDisponible,
    @JsonKey(name: 'tiene_cupo') @Default(false) bool tieneCupo,
    @JsonKey(name: 'cupo_maximo') int? cupoMaximo,
    @JsonKey(name: 'lugares_ocupados') @Default([]) List<String> lugaresOcupados,
    @JsonKey(name: 'lugares_por_fecha', fromJson: _parseLugaresPorFecha)
    @Default({})
    Map<String, List<String>> lugaresPorFecha,
    @JsonKey(name: 'alumnos_inscritos', fromJson: _parseIntList) @Default([]) List<int> alumnosInscritos,
    @JsonKey(name: 'area_id') int? areaId,
    @JsonKey(name: 'plano') ActivityAreaPlanoModel? plano,
  }) = _ActivityScheduleModel;

  factory ActivityScheduleModel.fromJson(Map<String, dynamic> json) =>
      _$ActivityScheduleModelFromJson(json);
}
