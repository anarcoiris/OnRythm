# Compatibilidad Android 12-16

## Configuración Actual

### Versiones Soportadas
- **minSdk**: Configurado por Flutter (típicamente API 21 - Android 5.0)
- **targetSdk**: Configurado por Flutter (típicamente API 34 - Android 14)
- **compileSdk**: Configurado por Flutter

### Permisos Requeridos por Versión

#### Android 12 (API 31)
- `FOREGROUND_SERVICE` - Requerido para servicios en foreground
- `FOREGROUND_SERVICE_MEDIA_PLAYBACK` - Tipo específico para reproducción de audio
- `POST_NOTIFICATIONS` - Para mostrar notificaciones (opcional pero recomendado)

#### Android 13+ (API 33+)
- `POST_NOTIFICATIONS` - **OBLIGATORIO** para mostrar notificaciones

#### Android 14+ (API 34+)
- Sin cambios adicionales críticos

### Foreground Service

El servicio de foreground ahora:
1. **NO se inicia al inicio** - Solo se inicia cuando se reproduce el metrónomo
2. **Manejo de errores mejorado** - No crashea si falla
3. **Compatibilidad por versión**:
   - Android 12+: Usa `FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK`
   - Android 8-11: Usa `startForeground` sin tipo específico
   - Android 7.1 y anteriores: Compatible pero sin garantías

### Cambios Implementados

1. **Inicio condicional**: El foreground service solo se inicia cuando se reproduce audio
2. **Verificación de plataforma**: Solo se ejecuta en Android
3. **Manejo de errores**: Errores no críticos, la app continúa funcionando
4. **Permisos específicos**: Agregado `FOREGROUND_SERVICE_MEDIA_PLAYBACK` para Android 12+

## Testing

Para probar en diferentes versiones de Android:

```bash
# Android 12 (API 31)
flutter run --release

# Verificar permisos
adb shell dumpsys package com.example.metronome | grep permission
```

## Problemas Conocidos y Soluciones

### Crash al iniciar
- **Causa**: Foreground service iniciándose al inicio
- **Solución**: Removido inicio automático, ahora solo cuando se reproduce

### Permisos faltantes
- **Causa**: Android 12+ requiere permisos específicos
- **Solución**: Agregados permisos en AndroidManifest.xml

### Notificaciones no aparecen
- **Causa**: Android 13+ requiere permiso POST_NOTIFICATIONS
- **Solución**: Permiso agregado, usuario debe aceptar en primera ejecución

