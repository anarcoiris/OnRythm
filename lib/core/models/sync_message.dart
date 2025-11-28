class SyncMessage {
  final String type; // "schedule_beats", "tempo_update", "ping", "pong", etc.
  final Map<String, dynamic> payload;
  final int timestamp;

  SyncMessage({
    required this.type,
    required this.payload,
    required this.timestamp,
  });

  factory SyncMessage.fromJson(Map<String, dynamic> json) {
    return SyncMessage(
      type: json['type'] as String,
      payload: Map<String, dynamic>.from(json['payload'] as Map),
      timestamp: json['timestamp'] as int,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'type': type,
      'payload': payload,
      'timestamp': timestamp,
    };
  }

  static SyncMessage scheduleBeats(Map<String, dynamic> scheduleData) {
    return SyncMessage(
      type: 'schedule_beats',
      payload: scheduleData,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage tempoUpdate(int bpm, int updatedAtMs) {
    return SyncMessage(
      type: 'tempo_update',
      payload: {
        'bpm': bpm,
        'updated_at_ms': updatedAtMs,
      },
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage ping(int t1) {
    return SyncMessage(
      type: 'ping',
      payload: {'t1': t1},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage pong(int t1, int t2) {
    return SyncMessage(
      type: 'pong',
      payload: {'t1': t1, 't2': t2},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage timeQuery() {
    return SyncMessage(
      type: 'time_query',
      payload: {},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage timeResponse(int serverTimeMs) {
    return SyncMessage(
      type: 'time_response',
      payload: {'server_time_ms': serverTimeMs},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage leaderHandoff(String newLeaderId) {
    return SyncMessage(
      type: 'leader_handoff',
      payload: {'new_leader_id': newLeaderId},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage roomUpdate(Map<String, dynamic> roomData) {
    return SyncMessage(
      type: 'room_update',
      payload: roomData,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage participantList(List<Map<String, dynamic>> participants) {
    return SyncMessage(
      type: 'participant_list',
      payload: {'participants': participants},
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage playbackConfigUpdate(Map<String, dynamic> config) {
    return SyncMessage(
      type: 'playback_config',
      payload: config,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }

  static SyncMessage preferencesUpdate(
    String participantId,
    Map<String, dynamic> preferences,
  ) {
    return SyncMessage(
      type: 'preferences_update',
      payload: {
        'participant_id': participantId,
        'preferences': preferences,
      },
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
  }
}

