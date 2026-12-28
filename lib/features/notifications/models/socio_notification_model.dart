/// Estatus explícito de notificación para el socio en la app móvil.
enum SocioNotificationStatus {
  recibido,
  leido;

  static SocioNotificationStatus fromRaw(String? raw, {bool? isRead}) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized == 'leido' || normalized == 'leído' || isRead == true) {
      return SocioNotificationStatus.leido;
    }
    return SocioNotificationStatus.recibido;
  }

  String get apiValue =>
      this == SocioNotificationStatus.leido ? 'leido' : 'recibido';

  String get displayLabel =>
      this == SocioNotificationStatus.leido ? 'Leído' : 'Recibido';
}

class SocioNotificationModel {
  final int id;
  final int socioId;
  final String tipo;
  final String titulo;
  final String cuerpo;
  final SocioNotificationStatus estatus;
  final String? referenciaTipo;
  final int? referenciaId;
  final DateTime? receivedAt;
  final DateTime? readAt;
  final DateTime? createdAt;

  const SocioNotificationModel({
    required this.id,
    required this.socioId,
    required this.tipo,
    required this.titulo,
    required this.cuerpo,
    required this.estatus,
    this.referenciaTipo,
    this.referenciaId,
    this.receivedAt,
    this.readAt,
    this.createdAt,
  });

  bool get isRead => estatus == SocioNotificationStatus.leido;
  bool get isReceivedUnread => estatus == SocioNotificationStatus.recibido;

  factory SocioNotificationModel.fromJson(Map<String, dynamic> json) {
    return SocioNotificationModel(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      socioId: int.tryParse(json['socio_id']?.toString() ?? '') ?? 0,
      tipo: (json['tipo']?.toString().trim().isNotEmpty == true)
          ? json['tipo'].toString().trim()
          : 'general',
      titulo: json['titulo']?.toString() ?? '',
      cuerpo: json['cuerpo']?.toString() ?? '',
      estatus: SocioNotificationStatus.fromRaw(
        json['estatus']?.toString(),
        isRead: json['is_read'] == true,
      ),
      referenciaTipo: json['referencia_tipo']?.toString(),
      referenciaId: json['referencia_id'] != null
          ? int.tryParse(json['referencia_id'].toString())
          : null,
      receivedAt: _tryParseDate(json['received_at']),
      readAt: _tryParseDate(json['read_at']),
      createdAt: _tryParseDate(json['created_at']),
    );
  }

  SocioNotificationModel copyWith({
    SocioNotificationStatus? estatus,
    DateTime? receivedAt,
    DateTime? readAt,
  }) {
    return SocioNotificationModel(
      id: id,
      socioId: socioId,
      tipo: tipo,
      titulo: titulo,
      cuerpo: cuerpo,
      estatus: estatus ?? this.estatus,
      referenciaTipo: referenciaTipo,
      referenciaId: referenciaId,
      receivedAt: receivedAt ?? this.receivedAt,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }

  static DateTime? _tryParseDate(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text)?.toLocal();
  }
}
