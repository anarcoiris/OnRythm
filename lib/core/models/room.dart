import 'playback_config.dart';

class Room {
  final String id;
  final String code;
  final String? name;
  final DateTime createdAt;
  final List<String> participantIds;
  final String? leaderId;
  final String? adminId; // ID del creador/administrador de la sala
  final RoomPlaybackConfig playbackConfig;
  final Map<String, ParticipantPreferences> participantPreferences;

  Room({
    required this.id,
    required this.code,
    this.name,
    required this.createdAt,
    required this.participantIds,
    this.leaderId,
    this.adminId,
    RoomPlaybackConfig? playbackConfig,
    Map<String, ParticipantPreferences>? participantPreferences,
  })  : playbackConfig = playbackConfig ?? RoomPlaybackConfig.defaults(),
        participantPreferences =
            participantPreferences ?? <String, ParticipantPreferences>{};

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] as String,
      code: json['code'] as String,
      name: json['name'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String),
      participantIds: List<String>.from(json['participant_ids'] as List),
      leaderId: json['leader_id'] as String?,
      adminId: json['admin_id'] as String?,
      playbackConfig: json['playback_config'] != null
          ? RoomPlaybackConfig.fromJson(
              Map<String, dynamic>.from(json['playback_config']),
            )
          : RoomPlaybackConfig.defaults(),
      participantPreferences: (json['participant_preferences'] as Map<String, dynamic>?)
              ?.map(
            (key, value) => MapEntry(
              key,
              ParticipantPreferences.fromJson(
                Map<String, dynamic>.from(value as Map),
              ),
            ),
          ) ??
          <String, ParticipantPreferences>{},
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'name': name,
      'created_at': createdAt.toIso8601String(),
      'participant_ids': participantIds,
      'leader_id': leaderId,
      'admin_id': adminId,
      'playback_config': playbackConfig.toJson(),
      'participant_preferences': participantPreferences.map(
        (key, value) => MapEntry(key, value.toJson()),
      ),
    };
  }

  Room copyWith({
    String? id,
    String? code,
    String? name,
    DateTime? createdAt,
    List<String>? participantIds,
    String? leaderId,
    String? adminId,
    RoomPlaybackConfig? playbackConfig,
    Map<String, ParticipantPreferences>? participantPreferences,
  }) {
    return Room(
      id: id ?? this.id,
      code: code ?? this.code,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      participantIds: participantIds ?? this.participantIds,
      leaderId: leaderId ?? this.leaderId,
      adminId: adminId ?? this.adminId,
      playbackConfig: playbackConfig ?? this.playbackConfig,
      participantPreferences:
          participantPreferences ?? this.participantPreferences,
    );
  }
}

