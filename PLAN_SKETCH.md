# Plan definitivo — Metrónomo compartido (Flutter)

**Versión:** 1.0  
**Propósito:** App Android (compilable para otras plataformas) que permita a varios músicos sincronizar un metrónomo con precisión práctica para ensayos y conciertos.

---

## 1. Resumen ejecutivo
Aplicación móvil Flutter orientada a sincronía de metrónomos entre varios dispositivos. La idea central: **no transmitir audio**, sino transmitir instrucciones de programación de pulsos con **timestamps absolutos** basados en un tiempo de referencia compartido (preferiblemente tiempo de internet / epoch Unix) y reproducir clicks localmente con scheduling de alta precisión. Esto minimiza ancho de banda y permite latencia predecible.

**Mejoras clave respecto al borrador previo:**
- Uso explícito de **tiempo absoluto (Unix / NTP / HTTPS time)** como referencia primaria o fallback para iniciar el metrónomo y programar beats.  
- Flujo de trabajo que admite **modo leader** (un director) y **modo leaderless** (todos usan el mismo epoch start).  
- Estrategias de compensación y corrección de fase para mantener sincronía en presencia de jitter.

---

## 2. Objetivos y métricas de éxito
- Sincronía audible: **desfase medio < 30 ms** entre dispositivos en LAN; objetivo óptimo < 10–20 ms en condiciones buenas.  
- Inicio sincronizado usando timestamps absolutos (ej. `start_time = epoch_ms + 3000`).  
- Buffer configurable: 20–300 ms según tolerancia (ensayo vs concierto).  
- Failover robusto: reconexión automática, leader handoff, y sincronía usando NTP/HTTPS si signaling falla.

---

## 3. Alcance por lanzamientos
**MVP**
- Crear/entrar en sala (código/QR).  
- Leader que fija BPM, compás, sonidos, count-in.  
- Sincronización por WebRTC DataChannel (p2p) con signaling via WebSocket.  
- Clock sync simplificado (ping/pong) y/o uso de tiempo de internet para start absolute.  
- Scheduling local de clicks (Dart prototipo; plugin nativo opcional).  
- Foreground service Android.

**v1**
- Auto-calibración, subdivisiones, vibración, diferentes sonidos por acento.  
- Elect new leader on disconnect.  

**v2+**
- Ableton Link compatibility, MIDI clock, LAN multicast low-latency, DMX lighting sync.

---

## 4. Arquitectura (alto nivel)
- **Cliente Flutter**
  - UI (Flutter).  
  - Sync Engine (Dart): manejo de mensajes, clock sync, scheduling de eventos.  
  - Audio Engine: reproducción local de clicks (Dart con plugin nativo para alta precisión).  
  - Background/foreground service (Android).
- **Servidores**
  - Signaling Server (WebSocket / HTTP) — Node.js o similar.  
  - TURN server (coturn) opcional para NAT traversal.

**Topología preferida:** WebRTC DataChannel P2P para control. Fallback a WebSocket relay si P2P no es posible.

---

## 5. Protocolo de sincronización final (detallado)
### Principio
- Toda instrucción crítica (`schedule_beats`, `start`, `stop`) **incluye timestamps absolutos** en epoch milliseconds (UTC).  
- Cada cliente convierte el `start_time` a su reloj local usando un *offset* estimado para reproducir en el instante correcto.

### Fuentes de tiempo y jerarquía
1. **Tiempo de internet (NTP / HTTPS time)** — preferible para establecer una referencia común.  
   - Cuando un dispositivo solicita tiempo, debe obtener `t_server_ms` de un servicio de confianza (NTP o REST `/time`).  
   - Android no siempre expone NTP en APIs públicas; usar: `ntp.org` via NTP client o un endpoint HTTPS que devuelva `Date` con cabezeras para estimar offset.
2. **Leader-canonical time** — si leader está presente y tiene buena conectividad, puede actuar como fuente de tiempo: leader envía `leader_time_ms` junto a pings para que clientes calculen offset.
3. **Fallback local ping/pong (simplified NTP)** — intercambio de timestamps entre client y leader para estimar RTT y offset.

> Regla: usar tiempo externo para **programar starts absolutos** (por ejemplo, `start_time_ms = internet_epoch_ms + 3000`). Si no hay acceso a tiempo de internet, usar leader-time + ping/pong.

### Algoritmo de sincronización (pasos)
1. Cliente pide tiempo de referencia (NTP/HTTPS). Registra RTT y estima `offset = t_server - t_local - RTT/2`. Mantener una media móvil del offset.  
2. Si hay leader, cliente realiza intercambio ping/pong con leader para estimar offset respecto al leader (si leader aporta tiempo, se sincroniza con la fuente externa si disponible).  
3. Leader decide `start_time_ms` (por ejemplo: `now_server + 3000`), envía `schedule_beats` con BPM, compás, `start_time_ms` y duración/count.  
4. Cada cliente convierte `start_time_local = start_time_ms - offset` y agenda ticks localmente.  
5. Durante reproducción, clientes monitorizan drift comparando los timestamps de evento con su reloj y aplican correcciones suaves (phase correction) cuando la desviación supera umbral.

### Mensajes clave (JSON)
- `time_query` / `time_response` — para obtener `server_time_ms` y `RTT`.  
- `ping` / `pong` — para medir RTT y offset con leader.  
- `schedule_beats`: `{ id, bpm, meter: "4/4", start_time_ms, interval_ms, count, accent_pattern }`  
- `tempo_update`: `{ bpm, updated_at_ms }`  
- `leader_hand_off` / `room_update` / `participant_list`  

(Ejemplos concretos y payloads están incluidos en la sección de Appendix del prototipo de mensajes.)

---

## 6. Compensación de latencia y corrección de drift
- **Buffer de seguridad configurable**: por defecto 150 ms (ensayo), configurable a 30–50 ms (con calibración) para conciertos.  
- **Corrección suave**: ajustar la fase mediante micro-variaciones en el scheduling (p. ej. acelerar/desacelerar ligeramente el tempo local en ±0.2% hasta corregir desfase).  
- **Corrección dura**: si desfase > 100 ms y persistente, re-sincronizar inmediatamente (re-agendar próximos N beats).  
- **Resiliencia a packet loss**: líder reenvía schedule periódicamente (por ejemplo, cada 8 compases) con identificadores y timestamps para permitir corrección.

---

## 7. Audio engine y scheduling
- **Principio:** generar o reproducir un sample corto de click localmente con sample-accurate timing.
- **Recomendación Android (alta precisión):** plugin nativo que use Oboe (C++) o `AudioTrack` (Kotlin) con buffers de salida y scheduling por sample frame timestamp.  
- **Prototipo rápido:** usar `just_audio` o `audioplayers` para MVP, pero migrar a plugin nativo si se necesita precisión < 20 ms.  
- **Generación de sonido:** samples PCM pre-cargados y/o síntesis simple (windowed sine / impulse). Permitir selección de timbre, frecuencia y volumen.
- **Scheduling:** planificar eventos futuros y encolar audio en buffers en tiempo (no depender de timers Dart exclusivamente para disparo).

---

## 8. UI / UX (principales pantallas)
- **Home:** crear sala / unirse (código / QR).  
- **Sala:** lista de participantes, gráficos de latencia, controls globales (BPM, compás, start/stop, count-in), presets sonido.  
- **Calibración:** test de latencia (ping), slider de compensación manual y prueba sonora.  
- **Playback:** animación visual sincronizada y control de subdivisiones y acentos.

---

## 9. Gestión de roles y fallos
- **Leader model:** leader envía schedules. Leader puede transferir rol o se elige nuevo leader por orden de llegada.  
- **Leaderless option:** los dispositivos acuerdan un `start_time_ms` usando tiempo de internet y todos reproducen localmente; útil cuando no hay leader o para redundancia.  
- **Reconnect:** al reconectar, cliente solicita estado actual (último schedule + tiempo) y re-sincroniza.

---

## 10. Señalización y API del servidor (esqueleto)
**Endpoints (signaling server):**
- `POST /rooms` → crea sala, devuelve room_id y token.  
- `POST /rooms/:id/join` → añade participante, devuelve token/ICE info.  
- WebSocket `/ws` → intercambio de signaling messages (offer/answer/ice) y mensajes de control fallback (si no WebRTC).  
- `GET /time` → devuelve timestamp del servidor y cabezeras para estimar RTT (útil si no se quiere usar NTP directo).

**Mensajes WebSocket:**
- `signal`: { type: "offer/answer/ice" }  
- `control`: { type: "schedule_beats" | "tempo_update" | "ping" | ... , payload }

---

## 11. Seguridad y privacidad
- WSS/TLS para signaling y HTTPS para endpoints.  
- Rooms protegidos con token/clave corta y opcional password.  
- Cifrado implicado en WebRTC DataChannel (DTLS).  
- Políticas de datos: no almacenar audio por defecto; almacenar solo logs mínimos si el usuario lo acepta.

---

## 12. Requisitos Android y permisos
- Foreground service para mantener audio activo y prevenir Doze.  
- WAKE_LOCK opcional para sesiones largas.  
- Permisos para Bluetooth/MIDI si se integran dispositivos externos.  
- Pruebas en diferentes perfiles de energía y dispositivos.

---

## 13. Pruebas y métricas
- Pruebas unitarias del engine: simular offsets, pérdida de paquetes, jitter.  
- Pruebas reales: LAN Wi‑Fi, Hotspot, 4G/5G con 2–12 dispositivos.  
- Métricas a registrar: RTT medio, drift medio, número de resyncs, tiempo hasta reconexión.

---

## 14. Roadmap y hitos (sugerido)
**Sprints (2 semanas)**
- Sprint 1: prototipo Flutter — crear/join room, signaling WebSocket, simple ping/pong, reproducir click localmente con `audioplayers`.  
- Sprint 2: implementar clock sync (HTTP time / ping-pong) y scheduling de start_time absoluto. UI básico.  
- Sprint 3: WebRTC DataChannel + leader model + foreground service Android.  
- Sprint 4: plugin nativo Android (Oboe/AudioTrack) para scheduling de alta precisión.  
- Sprint 5: calibración automática, tests en banda real, ajustes de UX.  

---

## 15. MVP checklist (resumido)
- [ ] Crear/Unirse sala (code/QR)  
- [ ] Signaling server básico (WebSocket)  
- [ ] Reproducción local de click (prototipo)  
- [ ] Clock sync básico (HTTP time / ping-pong)  
- [ ] Envío `schedule_beats` con `start_time_ms` absoluto  
- [ ] Foreground service Android  
- [ ] Latency indicator + calibración simple  

---

## 16. Appendix: ejemplos JSON (rápido)
**time_response**
```json
{ "type": "time_response", "server_time_ms": 1700812345678 }
```

**ping / pong simplificado**
```json
{ "type": "ping", "t1": 1700812345600 }
{ "type": "pong", "t1":1700812345600, "t2":1700812345620 }
```

**schedule_beats**
```json
{
  "type": "schedule_beats",
  "id": "sched-001",
  "bpm": 120,
  "meter": "4/4",
  "start_time_ms": 1700812349000,
  "interval_ms": 500,
  "count": 256,
  "accent_pattern": [1,0,0,0]
}
```

---

## 17. Riesgos y mitigaciones
- **Riesgo:** latencia de red muy elevada → **Mitigación:** aumentar buffer y usar modo local/hotspot o leaderless con mayor buffer.  
- **Riesgo:** precisión limitada por audio stack de Android → **Mitigación:** plugin nativo con Oboe y pruebas por dispositivo.  
- **Riesgo:** NAT/TURN penalties → **Mitigación:** signaling + TURN opcional, y fallback WebSocket.

---

## 18. Próximos pasos sugeridos (elige uno)
1. Implementar PoC Flutter: sala + WebSocket + schedule_beats + click local (rápido).  
2. Diseñar y desplegar signaling server mínimo (endpoints + WS).  
3. Escribir el esqueleto del plugin nativo Android para scheduling con Oboe/AudioTrack.  

---

*Fin del plan definitivo — si quieres, te implemento ahora el punto 1 (PoC en Flutter) o el punto 3 (esqueleto nativo) según prefieras.*

