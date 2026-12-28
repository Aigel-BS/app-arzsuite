class FamilyAgendaItem {
  final int id;
  final int? clubId;
  final int? actividadId;
  final int? equipoId;
  final int? horarioId;
  final String? fechaSesion;
  final String? fechaFinPlan;
  final String? planNombre;
  final int? numSesion;
  final int? totalSesionesPlan;
  final bool canReschedule;
  final String tipo; // 'clase' o 'partido'
  final int timestamp;
  final String timeBlock;
  final String durationStr;
  final String title;
  final String subtitle;
  final String personName;
  final String socioId;
  final String icon;
  final String colorHex;
  final bool isMatch;
  final String? lugarSeleccionado;
  final String? bannerUrl;
  final String? profesorName;
  final String? timeRange;
  final String? paymentStatus;
  final bool isClinic;
  final int? clinicId;
  final int? cycleNumber;
  final String? qrToken;
  final String? periodLabel;
  final int attendancesCount;

  FamilyAgendaItem({
    required this.id,
    this.clubId,
    this.actividadId,
    this.equipoId,
    this.horarioId,
    this.fechaSesion,
    this.fechaFinPlan,
    this.planNombre,
    this.numSesion,
    this.totalSesionesPlan,
    this.canReschedule = false,
    required this.tipo,
    required this.timestamp,
    required this.timeBlock,
    required this.durationStr,
    required this.title,
    required this.subtitle,
    required this.personName,
    required this.socioId,
    required this.icon,
    required this.colorHex,
    required this.isMatch,
    this.lugarSeleccionado,
    this.bannerUrl,
    this.profesorName,
    this.timeRange,
    this.paymentStatus,
    this.isClinic = false,
    this.clinicId,
    this.cycleNumber,
    this.qrToken,
    this.periodLabel,
    this.attendancesCount = 0,
  });

  factory FamilyAgendaItem.fromJson(Map<String, dynamic> json) {
    return FamilyAgendaItem(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      clubId: int.tryParse(json['club_id']?.toString() ?? ''),
      actividadId: int.tryParse(json['actividad_id']?.toString() ?? ''),
      equipoId: int.tryParse(json['equipo_id']?.toString() ?? ''),
      horarioId: int.tryParse(json['horario_id']?.toString() ?? ''),
      fechaSesion: json['fecha_sesion']?.toString(),
      fechaFinPlan: json['fecha_fin_plan']?.toString(),
      planNombre: json['plan_nombre']?.toString(),
      numSesion: int.tryParse(json['num_sesion']?.toString() ?? ''),
      totalSesionesPlan:
          int.tryParse(json['total_sesiones_plan']?.toString() ?? ''),
      canReschedule: json['can_reschedule'] == true,
      tipo: json['tipo']?.toString() ?? 'clase',
      timestamp: int.tryParse(json['timestamp']?.toString() ?? '0') ?? 0,
      timeBlock: json['time_block']?.toString() ?? '',
      durationStr: json['duration_str']?.toString() ?? '1.0 hrs',
      title: json['title']?.toString() ?? '',
      subtitle: json['subtitle']?.toString() ?? '',
      personName: json['person_name']?.toString() ?? '',
      socioId: json['socio_id']?.toString() ?? '',
      icon: json['icon']?.toString() ?? 'event',
      colorHex: json['color_hex']?.toString() ?? '#333333',
      isMatch: json['is_match'] == true,
      lugarSeleccionado: json['lugar_seleccionado']?.toString(),
      bannerUrl: json['banner_url']?.toString(),
      profesorName: json['profesor_name']?.toString(),
      timeRange: json['time_range']?.toString(),
      paymentStatus: json['payment_status']?.toString(),
      isClinic: json['is_clinic'] == true,
      clinicId: int.tryParse(json['clinic_id']?.toString() ?? ''),
      cycleNumber: int.tryParse(json['cycle_number']?.toString() ?? ''),
      qrToken: json['qr_token']?.toString(),
      periodLabel: json['period_label']?.toString(),
      attendancesCount:
          int.tryParse(json['attendances_count']?.toString() ?? '0') ?? 0,
    );
  }
}
