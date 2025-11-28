# Mejoras de Sincronización - Mitigación de Latencia

## Resumen

Se han implementado mejoras significativas en el sistema de sincronización para reducir y mitigar la latencia usando tiempo de internet coordinado.

## Mejoras Implementadas

### 1. Sincronización Mejorada con Tiempo de Internet

#### ClockSyncService Mejorado
- **Múltiples muestras**: Realiza 3-5 mediciones y promedia los resultados para mayor precisión
- **Promedio ponderado**: Da más peso a mediciones con menor RTT (Round-Trip Time)
- **Múltiples servidores**: Intenta con varios servidores de tiempo para mayor confiabilidad
- **Sincronización periódica**: Se sincroniza automáticamente cada 30 segundos para mantener precisión

#### Cálculo de Offset Mejorado
```dart
// Offset = serverTime - localTime - (RTT / 2)
// Considera el tiempo medio entre inicio y fin de la petición
final midTime = startTime + (rtt / 2);
final offset = serverTime - midTime;
```

### 2. Uso de Tiempo Absoluto de Internet

#### En SyncEngine
- **Tiempo coordinado**: El leader usa tiempo de internet absoluto al programar beats
- **Conversión automática**: Los followers convierten el tiempo absoluto a su tiempo local usando el offset
- **Sin dependencia de latencia de red**: Cada dispositivo programa basándose en su reloj local ajustado

#### Flujo de Sincronización
1. Leader obtiene tiempo de internet: `internetTime = getSyncedTime()`
2. Leader programa beat en futuro: `startTime = internetTime + 3000ms`
3. Leader envía `schedule_beats` con `startTime` (tiempo absoluto de internet)
4. Follower recibe `startTime` y convierte: `localTime = toLocalTime(startTime)`
5. Follower programa beat en su reloj local ajustado

### 3. Calibración Automática

#### Características
- **Calibración múltiple**: Realiza 5 mediciones consecutivas
- **Estadísticas**: Calcula offset promedio, RTT promedio y precisión (desviación estándar)
- **Ajuste manual**: Permite ajuste manual del offset para compensar latencia de audio
- **Indicadores visuales**: Muestra estado de sincronización en tiempo real

### 4. Indicadores de Sincronización

#### LatencyIndicator Mejorado
- Muestra offset de sincronización
- Muestra precisión estimada
- Indica si está sincronizado
- Colores según calidad de sincronización:
  - Verde: < 10ms offset
  - Naranja: 10-50ms offset
  - Rojo: > 50ms offset

## Beneficios

### Reducción de Latencia
- **Eliminación de latencia de red**: Al usar tiempo absoluto, no se depende de la latencia de red para programar beats
- **Precisión mejorada**: Múltiples muestras y promedio ponderado reducen errores
- **Compensación automática**: El offset se actualiza periódicamente

### Sincronización Robusta
- **Múltiples fuentes**: Si un servidor falla, intenta con otros
- **Sincronización continua**: Se mantiene sincronizado automáticamente
- **Tolerancia a fallos**: Funciona incluso si algunos servidores no responden

### Precisión Mejorada
- **Offset preciso**: Cálculo considerando RTT medio
- **Precisión medible**: Se calcula y muestra la precisión estimada
- **Ajuste fino**: Permite ajuste manual para casos especiales

## Uso

### Para el Leader
1. Al iniciar, el sistema se sincroniza automáticamente con tiempo de internet
2. Al programar beats, usa `getSyncedTime()` para obtener tiempo absoluto
3. Envía beats con timestamps absolutos de internet

### Para los Followers
1. Se sincronizan automáticamente al unirse
2. Reciben beats con timestamps absolutos
3. Convierten a tiempo local usando su offset calculado
4. Programan beats en su reloj local ajustado

### Calibración Manual
1. Ir a pantalla de Calibración
2. Presionar "Calibrar Ahora"
3. Revisar offset y precisión
4. Ajustar manualmente si es necesario (para compensar latencia de audio)

## Métricas Objetivo

- **Offset objetivo**: < 10ms
- **Precisión objetivo**: < 5ms desviación estándar
- **RTT objetivo**: < 100ms
- **Sincronización de beats**: < 30ms desfase entre dispositivos

## Próximas Mejoras

1. **Plugin nativo Android**: Usar Oboe para audio de alta precisión (< 10ms)
2. **Compensación de latencia de audio**: Medir y compensar latencia del sistema de audio
3. **Sincronización con servidor propio**: Servidor de tiempo dedicado para menor latencia
4. **Calibración automática continua**: Ajuste automático del offset durante reproducción


