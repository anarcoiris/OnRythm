import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_web_socket/shelf_web_socket.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:shelf_cors_headers/shelf_cors_headers.dart';

void main(List<String> args) async {
  final port = int.parse(Platform.environment['PORT'] ?? '8080');
  final app = Router();

  // Almacenamiento en memoria de salas y conexiones
  final rooms = <String, Room>{};
  final connections = <String, WebSocketChannel>{};

  // Endpoint para obtener tiempo del servidor
  app.get('/api/time', (Request request) {
    final now = DateTime.now().millisecondsSinceEpoch;
    return Response.ok(
      jsonEncode({'server_time_ms': now}),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // Endpoint para crear una sala
  app.post('/api/rooms', (Request request) async {
    final roomId = DateTime.now().millisecondsSinceEpoch.toString();
    final code = _generateRoomCode();
    
    final room = Room(
      id: roomId,
      code: code,
      createdAt: DateTime.now(),
      participants: [],
    );
    
    rooms[roomId] = room;

    return Response.ok(
      jsonEncode(room.toJson()),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // Endpoint para unirse a una sala
  app.post('/api/rooms/<roomId>/join', (Request request, String roomId) async {
    if (!rooms.containsKey(roomId)) {
      return Response.notFound('Room not found');
    }

    final room = rooms[roomId]!;
    final body = await request.readAsString();
    final data = jsonDecode(body) as Map<String, dynamic>;
    final participantId = data['participant_id'] as String? ?? 
        DateTime.now().millisecondsSinceEpoch.toString();

    room.participants.add(participantId);

    return Response.ok(
      jsonEncode({
        'room': room.toJson(),
        'participant_id': participantId,
      }),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // Endpoint para obtener estado de una sala
  app.get('/api/rooms/<roomId>', (Request request, String roomId) {
    if (!rooms.containsKey(roomId)) {
      return Response.notFound('Room not found');
    }

    return Response.ok(
      jsonEncode(rooms[roomId]!.toJson()),
      headers: {'Content-Type': 'application/json'},
    );
  });

  // WebSocket handler
  final wsHandler = webSocketHandler((WebSocketChannel channel) {
    String? participantId;
    String? roomId;

    channel.stream.listen(
      (message) {
        try {
          final data = jsonDecode(message as String) as Map<String, dynamic>;
          final type = data['type'] as String;

          switch (type) {
            case 'connect':
              participantId = data['participant_id'] as String?;
              roomId = data['room_id'] as String?;
              if (participantId != null && roomId != null) {
                connections[participantId!] = channel;
                _broadcastToRoom(roomId!, rooms, connections, {
                  'type': 'participant_joined',
                  'participant_id': participantId,
                });
              }
              break;
            case 'signal':
              // WebRTC signaling
              final targetId = data['target_id'] as String?;
              if (targetId != null && connections.containsKey(targetId)) {
                connections[targetId]!.sink.add(message);
              }
              break;
            case 'control':
              // Control messages (schedule_beats, tempo_update, etc.)
              if (roomId != null) {
                _broadcastToRoom(roomId!, rooms, connections, data);
              }
              break;
            default:
              // Forward message to room
              if (roomId != null) {
                _broadcastToRoom(roomId!, rooms, connections, data);
              }
          }
        } catch (e) {
          // Error parsing message
        }
      },
      onDone: () {
        if (participantId != null) {
          connections.remove(participantId);
          if (roomId != null) {
            _broadcastToRoom(roomId!, rooms, connections, {
              'type': 'participant_left',
              'participant_id': participantId,
            });
          }
        }
      },
      onError: (error) {
        // Handle error
      },
    );
  });

  app.get('/ws', wsHandler);

  // Aplicar CORS
  final handler = Pipeline()
      .addMiddleware(corsHeaders())
      .addMiddleware(logRequests())
      .addHandler(app);

  final server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
  print('Server running on http://${server.address.host}:${server.port}');
}

void _broadcastToRoom(
  String roomId,
  Map<String, Room> rooms,
  Map<String, WebSocketChannel> connections,
  Map<String, dynamic> message,
) {
  if (!rooms.containsKey(roomId)) return;

  final room = rooms[roomId]!;
  final messageStr = jsonEncode(message);

  for (final participantId in room.participants) {
    if (connections.containsKey(participantId)) {
      try {
        connections[participantId]!.sink.add(messageStr);
      } catch (e) {
        // Connection error
      }
    }
  }
}

String _generateRoomCode() {
  const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
  final random = DateTime.now().millisecondsSinceEpoch;
  final code = StringBuffer();
  var value = random;
  for (int i = 0; i < 6; i++) {
    code.write(chars[value % chars.length]);
    value ~/= chars.length;
  }
  return code.toString();
}

class Room {
  final String id;
  final String code;
  final DateTime createdAt;
  final List<String> participants;

  Room({
    required this.id,
    required this.code,
    required this.createdAt,
    required this.participants,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'code': code,
      'created_at': createdAt.toIso8601String(),
      'participants': participants,
    };
  }
}

