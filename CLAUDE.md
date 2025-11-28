# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

A Flutter metronome app for synchronized multi-device playback. Musicians can create/join rooms and play beats in sync using internet time synchronization (NTP/HTTP time) with absolute timestamps. The app uses WebRTC DataChannel P2P for control messages (with WebSocket fallback) and local audio playback for precise timing.

**Core concept**: Don't stream audio, stream beat scheduling instructions with absolute timestamps (Unix epoch milliseconds) and render audio locally with high-precision scheduling.

## Commands

### Development Commands (Windows)
```powershell
# Install dependencies
flutter pub get

# Run the app (debug mode)
flutter run

# Build for Android
flutter build apk
flutter build appbundle

# Run tests
flutter test

# Analyze code
flutter analyze

# Run the signaling server
cd server
dart run lib/server.dart
```

### Testing Commands
```powershell
# Run a single test file
flutter test test/widget_test.dart

# Run tests with coverage
flutter test --coverage
```

## Architecture

### High-Level Structure

The app follows a layered architecture with clear separation of concerns:

1. **UI Layer** (`lib/features/`): Feature-based UI screens using MVVM pattern with Provider for state management
2. **Engine Layer** (`lib/engine/`): Core synchronization and scheduling logic
3. **Service Layer** (`lib/core/services/`): Network, audio, and clock sync services
4. **Model Layer** (`lib/core/models/`): Data models and DTOs

### Key Architectural Concepts

#### Time Synchronization Strategy
- **Primary**: NTP-based internet time sync with multiple samples and weighted averaging (lower RTT = higher weight)
- **Fallback**: HTTP time servers (worldtimeapi.org, timeapi.io)
- **Offset calculation**: `offset = serverTime - localTime - (RTT/2)`
- **Periodic sync**: Auto-syncs every 30 seconds to maintain accuracy
- All beat scheduling uses **absolute Unix epoch milliseconds**, not relative timestamps

#### Leader/Follower Model
- **Leader**: Programs beats using internet time and broadcasts `schedule_beats` messages with absolute timestamps
- **Followers**: Convert absolute timestamps to local time using their calculated offset and schedule beats locally
- **Leader handoff**: If leader disconnects, new leader is elected automatically

#### Beat Scheduling Flow
1. Leader gets synced time: `internetTime = clockSync.getSyncedTime()`
2. Leader schedules future start: `startTime = internetTime + 3000ms`
3. Leader broadcasts: `schedule_beats` with `startTimeMs` (absolute internet time)
4. Follower receives and converts: `localTime = clockSync.toLocalTime(startTimeMs)`
5. Follower schedules beats on local clock with adjusted timing

### Critical Components

#### SyncEngine (`lib/engine/sync_engine.dart`)
The heart of the synchronization system. Responsibilities:
- Orchestrates clock sync (NTP/HTTP time)
- Manages network message handling (ping/pong, schedule_beats, tempo_update)
- Converts between internet time and local time
- Coordinates beat scheduling for both leader and follower roles

#### BeatScheduler (`lib/engine/beat_scheduler.dart`)
Precise beat scheduling using Dart timers. Features:
- Schedules beats with millisecond precision
- Emits BeatEvents via stream
- Supports drift correction (soft: tempo adjustment, hard: full reschedule)
- Uses local time adjusted for clock offset

#### ClockSyncService (`lib/core/services/clock_sync_service.dart`)
Maintains time offset between local device and internet time:
- Performs multi-sample measurements (3-5 samples)
- Weighted averaging based on RTT
- Rolling offset history for smoothing
- Provides `getSyncedTime()`, `toLocalTime()`, `toServerTime()` conversions
- Periodic background sync to maintain accuracy

#### NetworkService (`lib/core/services/network_service.dart`)
Handles connectivity:
- WebSocket connection to signaling server
- WebRTC DataChannel for P2P communication (prepared but not fully implemented)
- Message serialization/deserialization
- Room creation and joining

### Message Protocol

All control messages are JSON with these key types:

- `time_query` / `time_response`: Get server time for offset calculation
- `ping` / `pong`: Measure RTT and offset with leader
- `schedule_beats`: Schedule beat sequence with absolute start time
  ```json
  {
    "id": "sched-001",
    "bpm": 120,
    "meter": "4/4",
    "start_time_ms": 1700812349000,
    "interval_ms": 500,
    "count": 256,
    "accent_pattern": [1,0,0,0]
  }
  ```
- `tempo_update`: Change tempo mid-playback
- `leader_handoff`: Transfer leader role

### Audio Engine Notes

Currently uses `just_audio` and `audioplayers` for MVP. Audio is generated procedurally (sine waves with exponential envelope) for different click sounds (tick, tock, beep, wood).

**Future improvement**: Native Android plugin using Oboe/AudioTrack for sample-accurate scheduling (<10ms precision).

### Service Dependencies

Provider injection hierarchy (see `main.dart`):
```
NetworkService (no deps)
ClockSyncService (no deps)
BeatScheduler (no deps)
LeaderService (NetworkService)
SyncEngine (ClockSyncService, BeatScheduler, NetworkService, LeaderService)
AudioService (no deps)
HomeViewModel (RoomService, NetworkService)
```

### Signaling Server

Located in `server/` directory, written in Dart using `shelf`:
- REST endpoints: `/api/time`, `/api/rooms`, `/api/rooms/:id/join`
- WebSocket endpoint: `/ws`
- Broadcasts messages to all room participants
- In-memory room storage (no persistence)

## State Management

Uses Provider package for dependency injection and ChangeNotifier pattern for reactive state:
- ViewModels extend ChangeNotifier
- Services are provided via Provider
- UI rebuilds on notifyListeners()

## Important Concepts

### Latency Mitigation
- Uses absolute time to eliminate network latency dependency
- Configurable buffer (default 150ms, calibratable to 30-50ms)
- Drift correction: soft (±0.2% tempo adjustment) or hard (full reschedule if >100ms drift)
- Periodic schedule retransmission for packet loss resilience

### Foreground Service
`ForegroundService` keeps the app alive on Android during playback to prevent Doze mode from killing the process.

### Calibration
`CalibrationScreen` allows users to:
- Run multiple sync measurements
- View offset, RTT, and precision stats
- Manually adjust offset for audio hardware latency compensation

## Known Limitations

- Audio precision limited by Dart timer accuracy (~10-20ms)
- WebRTC P2P setup prepared but not fully implemented (currently uses WebSocket relay)
- No audio assets included (click sounds are generated)
- Server uses in-memory storage (rooms lost on restart)

## Code Conventions

- Services are singletons provided via Provider
- All timestamps are Unix epoch milliseconds (int)
- Time conversions always go through ClockSyncService
- Network messages parsed via MessageParser utility
- Use `TimeUtils.now()` for consistent time access
