# Metronome Signaling Server

Servidor de señalización para la aplicación de metrónomo compartido.

## Instalación

```bash
cd server
dart pub get
```

## Ejecución

```bash
dart run lib/server.dart
```

El servidor se ejecutará en `http://localhost:8080` por defecto.

Puedes cambiar el puerto usando la variable de entorno `PORT`:

```bash
PORT=3000 dart run lib/server.dart
```

## Endpoints

### HTTP

- `GET /api/time` - Obtiene el tiempo del servidor en milisegundos
- `POST /api/rooms` - Crea una nueva sala
- `POST /api/rooms/:id/join` - Se une a una sala existente
- `GET /api/rooms/:id` - Obtiene el estado de una sala

### WebSocket

- `GET /ws` - Conexión WebSocket para señalización y mensajes de control

## Mensajes WebSocket

- `connect` - Conecta un participante a una sala
- `signal` - Mensajes de señalización WebRTC
- `control` - Mensajes de control (schedule_beats, tempo_update, etc.)

