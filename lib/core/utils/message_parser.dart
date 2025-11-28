import 'dart:convert';
import '../models/sync_message.dart';

class MessageParser {
  /// Parsea un mensaje JSON a SyncMessage
  static SyncMessage parse(String jsonString) {
    try {
      final json = jsonDecode(jsonString) as Map<String, dynamic>;
      return SyncMessage.fromJson(json);
    } catch (e) {
      throw FormatException('Error parsing message: $e');
    }
  }

  /// Serializa un SyncMessage a JSON string
  static String serialize(SyncMessage message) {
    return jsonEncode(message.toJson());
  }

  /// Valida que un mensaje tenga la estructura correcta
  static bool isValid(SyncMessage message) {
    return message.type.isNotEmpty &&
        message.payload.isNotEmpty &&
        message.timestamp > 0;
  }
}

