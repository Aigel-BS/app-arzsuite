class ClinicModel {
  final int id;
  final String name;
  final String? description;
  final String? venueDetails;
  final String status; // 'upcoming' | 'ongoing' | 'completed' | 'cancelled'
  final int activityId;
  final String? activityName;
  final String? activityTipo;
  final String icono;
  final String color;
  final String? bannerUrl;
  final int locationId;
  final String? locationName;
  final int clubId; // 1 = Hermes, 2 = Glaciar
  final String clubName;
  final int areaId;
  final String? areaName;
  final String? baseAreaName;
  final int instructorId;
  final String? instructorName;
  final String? baseInstructorName;
  final bool hasActiveSubstitution;
  final String daysOfWeek;
  final List<int> weekdays; // ISO 1=Lun .. 7=Dom
  final String startTime; // HH:mm
  final String endTime; // HH:mm
  final String timeRange; // "15:00 a 16:00"
  final int durationMinutes;
  final String durationStr; // "1 hora", "50 min", etc.
  final String startDate; // YYYY-MM-DD
  final String endDate; // YYYY-MM-DD
  final int currentCycle;
  final int? cycleId;
  final double price;
  final bool tieneCosto;
  final int maxCapacity;
  final int enrolledCount;
  final int cupoDisponible;
  final bool isFull;
  final List<int> enrolledSocioIds;
  final List<String> enrolledMemberNumbers;

  const ClinicModel({
    required this.id,
    required this.name,
    this.description,
    this.venueDetails,
    required this.status,
    required this.activityId,
    this.activityName,
    this.activityTipo,
    this.icono = 'sports',
    this.color = '#5C6F2B',
    this.bannerUrl,
    required this.locationId,
    this.locationName,
    required this.clubId,
    required this.clubName,
    required this.areaId,
    this.areaName,
    this.baseAreaName,
    required this.instructorId,
    this.instructorName,
    this.baseInstructorName,
    this.hasActiveSubstitution = false,
    required this.daysOfWeek,
    required this.weekdays,
    required this.startTime,
    required this.endTime,
    required this.timeRange,
    required this.durationMinutes,
    required this.durationStr,
    required this.startDate,
    required this.endDate,
    required this.currentCycle,
    this.cycleId,
    required this.price,
    required this.tieneCosto,
    required this.maxCapacity,
    required this.enrolledCount,
    required this.cupoDisponible,
    required this.isFull,
    this.enrolledSocioIds = const [],
    this.enrolledMemberNumbers = const [],
  });

  int? get startHour {
    final parts = startTime.split(':');
    if (parts.isEmpty) return null;
    return int.tryParse(parts.first);
  }

  factory ClinicModel.fromJson(Map<String, dynamic> json) {
    final rawWeekdays = (json['weekdays'] as List?) ?? const [];
    final parsedWeekdays = rawWeekdays
        .map((e) => int.tryParse(e.toString()))
        .whereType<int>()
        .where((d) => d >= 1 && d <= 7)
        .toList();

    final rawSocioIds = (json['enrolled_socio_ids'] as List?) ?? const [];
    final parsedSocioIds = rawSocioIds
        .map((e) => int.tryParse(e.toString()))
        .whereType<int>()
        .toList();

    final rawEntities = (json['enrolled_member_numbers'] as List?) ?? const [];
    final parsedEntities = rawEntities
        .map((e) => e.toString().trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final parsedPrice =
        double.tryParse(json['price']?.toString() ?? '0') ?? 0.0;
    final maxCap =
        int.tryParse(json['max_capacity']?.toString() ?? '15') ?? 15;
    final enrCount =
        int.tryParse(json['enrolled_count']?.toString() ?? '0') ?? 0;
    final spots = int.tryParse(json['cupo_disponible']?.toString() ?? '') ??
        (maxCap - enrCount).clamp(0, maxCap);

    final st = (json['start_time']?.toString() ?? '16:00');
    final et = (json['end_time']?.toString() ?? '17:00');
    final cleanSt = st.length >= 5 ? st.substring(0, 5) : st;
    final cleanEt = et.length >= 5 ? et.substring(0, 5) : et;

    return ClinicModel(
      id: int.tryParse(json['id']?.toString() ?? '0') ?? 0,
      name: json['name']?.toString() ?? 'Clínica Deportiva',
      description: json['description']?.toString(),
      venueDetails: json['venue_details']?.toString(),
      status: json['status']?.toString() ?? 'upcoming',
      activityId: int.tryParse(json['activity_id']?.toString() ?? '0') ?? 0,
      activityName: json['activity_name']?.toString(),
      activityTipo: json['activity_tipo']?.toString(),
      icono: json['icono']?.toString() ?? 'sports',
      color: json['color']?.toString() ?? '#5C6F2B',
      bannerUrl: json['banner_url']?.toString(),
      locationId: int.tryParse(json['location_id']?.toString() ?? '1') ?? 1,
      locationName: json['location_name']?.toString(),
      clubId: int.tryParse(json['club_id']?.toString() ?? '1') ?? 1,
      clubName: json['club_name']?.toString() ?? 'Hermes',
      areaId: int.tryParse(json['area_id']?.toString() ?? '0') ?? 0,
      areaName: json['area_name']?.toString(),
      baseAreaName: json['base_area_name']?.toString(),
      instructorId: int.tryParse(json['instructor_id']?.toString() ?? '0') ?? 0,
      instructorName: json['instructor_name']?.toString(),
      baseInstructorName: json['base_instructor_name']?.toString(),
      hasActiveSubstitution: json['has_active_substitution'] == true,
      daysOfWeek: json['days_of_week']?.toString() ?? '',
      weekdays: parsedWeekdays,
      startTime: cleanSt,
      endTime: cleanEt,
      timeRange: json['time_range']?.toString() ?? '$cleanSt a $cleanEt',
      durationMinutes:
          int.tryParse(json['duration_minutes']?.toString() ?? '60') ?? 60,
      durationStr: json['duration_str']?.toString() ?? '1 hora',
      startDate: json['start_date']?.toString() ?? '',
      endDate: json['end_date']?.toString() ?? '',
      currentCycle:
          int.tryParse(json['current_cycle']?.toString() ?? '1') ?? 1,
      cycleId: int.tryParse(json['cycle_id']?.toString() ?? ''),
      price: parsedPrice,
      tieneCosto: json['tiene_costo'] == true || parsedPrice > 0,
      maxCapacity: maxCap,
      enrolledCount: enrCount,
      cupoDisponible: spots,
      isFull: json['is_full'] == true || spots <= 0,
      enrolledSocioIds: parsedSocioIds,
      enrolledMemberNumbers: parsedEntities,
    );
  }
}

class ClinicCouponValidation {
  final String couponCode;
  final bool allowsOvercapacity;
  final String? studentName;
  final int? socioId;
  final String? validUntil;
  final int discountPercent;

  const ClinicCouponValidation({
    required this.couponCode,
    required this.allowsOvercapacity,
    this.studentName,
    this.socioId,
    this.validUntil,
    this.discountPercent = 100,
  });

  factory ClinicCouponValidation.fromJson(Map<String, dynamic> json) {
    return ClinicCouponValidation(
      couponCode: json['coupon_code']?.toString() ?? '',
      allowsOvercapacity: json['allows_overcapacity'] == true,
      studentName: json['student_name']?.toString(),
      socioId: int.tryParse(json['socio_id']?.toString() ?? ''),
      validUntil: json['valid_until']?.toString(),
      discountPercent:
          int.tryParse(json['discount_percent']?.toString() ?? '100') ?? 100,
    );
  }
}

class ClinicEnrolledPass {
  final int enrollmentId;
  final int clinicId;
  final int cycleNumber;
  final int? socioId;
  final String fullName;
  final String? memberNumber;
  final double amount;
  final String paymentStatus;
  final String paymentReference;
  final String qrToken;

  const ClinicEnrolledPass({
    required this.enrollmentId,
    required this.clinicId,
    required this.cycleNumber,
    this.socioId,
    required this.fullName,
    this.memberNumber,
    required this.amount,
    required this.paymentStatus,
    required this.paymentReference,
    required this.qrToken,
  });

  factory ClinicEnrolledPass.fromJson(Map<String, dynamic> json) {
    return ClinicEnrolledPass(
      enrollmentId: int.tryParse(json['enrollment_id']?.toString() ?? '0') ?? 0,
      clinicId: int.tryParse(json['clinic_id']?.toString() ?? '0') ?? 0,
      cycleNumber: int.tryParse(json['cycle_number']?.toString() ?? '1') ?? 1,
      socioId: int.tryParse(json['socio_id']?.toString() ?? ''),
      fullName: json['full_name']?.toString() ?? 'Socio',
      memberNumber: json['member_number']?.toString(),
      amount: double.tryParse(json['amount']?.toString() ?? '0') ?? 0.0,
      paymentStatus: json['payment_status']?.toString() ?? 'paid',
      paymentReference: json['payment_reference']?.toString() ?? '',
      qrToken: json['qr_token']?.toString() ?? '',
    );
  }
}
