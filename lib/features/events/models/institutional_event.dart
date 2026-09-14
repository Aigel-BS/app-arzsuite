import 'dart:convert';

class InstitutionalEvent {
  final int id;
  final String name;
  final String? kicker;
  final String eventType;
  final String? startDate;
  final String? endDate;
  final bool allDay;
  final String? bannerImageUrl;
  final String? locationName;
  final String? areaName;
  final String? placeName;
  final List<String> accessTypes;
  final bool hasRegistration;
  final bool hasDonations;
  final List<num>? donationAmounts;
  final List<String>? donationFrequencies;
  final String? donationLegend;
  final String? eventModality;
  final int? maxCapacity;
  final bool hasCost;
  final double? cost;
  final String? description;

  InstitutionalEvent({
    required this.id,
    required this.name,
    this.kicker,
    required this.eventType,
    this.startDate,
    this.endDate,
    required this.allDay,
    this.bannerImageUrl,
    this.locationName,
    this.areaName,
    this.placeName,
    required this.accessTypes,
    required this.hasRegistration,
    this.hasDonations = false,
    this.donationAmounts,
    this.donationFrequencies,
    this.donationLegend,
    this.eventModality,
    this.maxCapacity,
    this.hasCost = false,
    this.cost,
    this.description,
  });

  factory InstitutionalEvent.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic> extraData = {};
    if (json['extra_data'] is Map) {
      extraData = Map<String, dynamic>.from(json['extra_data']);
    } else if (json['extra_data'] is String) {
      try {
        extraData = jsonDecode(json['extra_data']);
      } catch (_) {}
    }
    return InstitutionalEvent(
      id: json['id'] is int ? json['id'] : int.tryParse(json['id'].toString()) ?? 0,
      name: json['name'] ?? '',
      kicker: json['kicker'],
      eventType: json['event_type'] ?? '',
      startDate: json['start_date'],
      endDate: json['end_date'],
      allDay: json['all_day'] == true || json['all_day'] == 1,
      bannerImageUrl: json['banner_image_url'],
      locationName: json['location_name'],
      areaName: json['area_name'],
      placeName: json['place_name'],
      accessTypes: json['access_types'] != null ? List<String>.from(json['access_types']) : [],
      hasRegistration: json['has_registration'] == true || json['has_registration'] == 1,
      hasDonations: json['has_donations'] == true || json['has_donations'] == 1,
      donationAmounts: json['donation_amounts'] is List ? List<num>.from(json['donation_amounts']) : null,
      donationFrequencies: json['donation_frequencies'] is List 
          ? List<String>.from(json['donation_frequencies']) 
          : (extraData['donation_frequencies'] is List
              ? List<String>.from(extraData['donation_frequencies'])
              : null),
      donationLegend: json['donation_legend'] ?? extraData['donation_legend'],
      eventModality: json['event_modality'],
      maxCapacity: json['max_capacity'] is int ? json['max_capacity'] : int.tryParse(json['max_capacity']?.toString() ?? ''),
      hasCost: json['has_cost'] == true || json['has_cost'] == 1,
      cost: json['cost'] != null ? double.tryParse(json['cost'].toString()) : null,
      description: json['description'],
    );
  }
}
