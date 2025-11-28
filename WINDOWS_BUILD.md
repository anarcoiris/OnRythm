# Compilación para Windows

## Requisitos

1. Flutter SDK instalado
2. Visual Studio con herramientas de C++
3. Windows 10/11

## Compilar

```bash
# Compilar para Windows
flutter build windows --release

# Ejecutar en modo debug
flutter run -d windows

# Ejecutar en modo release
flutter run -d windows --release
```

## Ejecutar Múltiples Instancias

Para ejecutar dos instancias en paralelo:

### Método 1: Usar diferentes puertos
```bash
# Terminal 1
flutter run -d windows --dart-define=PORT=8080

# Terminal 2  
flutter run -d windows --dart-define=PORT=8081
```

### Método 2: Ejecutar desde build
```bash
# Compilar
flutter build windows --release

# Ejecutar primera instancia
build\windows\x64\runner\Release\metronome.exe

# Ejecutar segunda instancia (nueva ventana)
start build\windows\x64\runner\Release\metronome.exe
```

## Notas

- El foreground service NO se ejecuta en Windows (solo Android)
- La app funciona normalmente sin el servicio
- Para pruebas P2P, ejecutar ambas instancias en la misma máquina

## Problemas Comunes

### Error de compilación
- Verificar que Visual Studio esté instalado
- Ejecutar `flutter doctor` para verificar configuración

### No se pueden ejecutar múltiples instancias
- Usar el método 2 (ejecutar desde build)
- O usar diferentes dispositivos virtuales

