import Flutter
import UIKit
import AVFoundation

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Configurar Audio Session para reproducción de audio
    do {
      let audioSession = AVAudioSession.sharedInstance()
      try audioSession.setCategory(.playback, mode: .default, options: [.mixWithOthers])
      try audioSession.setActive(true)
      
      // Registrar para interrupciones de audio
      NotificationCenter.default.addObserver(
        self,
        selector: #selector(handleInterruption(_:)),
        name: AVAudioSession.interruptionNotification,
        object: nil
      )
    } catch {
      print("Error configurando Audio Session: \(error)")
    }
    
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
  
  override func applicationWillResignActive(_ application: UIApplication) {
    // Mantener audio activo cuando la app entra en background
    do {
      let audioSession = AVAudioSession.sharedInstance()
      try audioSession.setActive(true)
    } catch {
      print("Error manteniendo Audio Session activa: \(error)")
    }
  }
  
  override func applicationDidBecomeActive(_ application: UIApplication) {
    // Reactivar audio session cuando la app vuelve al foreground
    do {
      let audioSession = AVAudioSession.sharedInstance()
      try audioSession.setActive(true)
    } catch {
      print("Error reactivando Audio Session: \(error)")
    }
  }
  
  // Manejar interrupciones de audio
  @objc func handleInterruption(_ notification: Notification) {
    guard let userInfo = notification.userInfo,
          let typeValue = userInfo[AVAudioSessionInterruptionTypeKey] as? UInt,
          let type = AVAudioSession.InterruptionType(rawValue: typeValue) else {
      return
    }
    
    switch type {
    case .began:
      // Interrupción comenzó (llamada, notificación, etc.)
      print("Interrupción de audio comenzó")
    case .ended:
      // Interrupción terminó, reactivar audio session
      if let optionsValue = userInfo[AVAudioSessionInterruptionOptionKey] as? UInt {
        let options = AVAudioSession.InterruptionOptions(rawValue: optionsValue)
        if options.contains(.shouldResume) {
          do {
            try AVAudioSession.sharedInstance().setActive(true)
            print("Audio session reactivada después de interrupción")
          } catch {
            print("Error reactivando audio session: \(error)")
          }
        }
      }
    @unknown default:
      break
    }
  }
}
