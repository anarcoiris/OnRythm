class DriftCorrector {
  static const double hardCorrectionThreshold = 100.0; // ms
  static const double softCorrectionThreshold = 10.0; // ms
  static const double maxTempoAdjustment = 0.002; // 0.2%

  /// Determina el tipo de corrección necesaria basado en el drift
  static CorrectionType getCorrectionType(double driftMs) {
    if (driftMs.abs() > hardCorrectionThreshold) {
      return CorrectionType.hard;
    } else if (driftMs.abs() > softCorrectionThreshold) {
      return CorrectionType.soft;
    }
    return CorrectionType.none;
  }

  /// Calcula el factor de ajuste de tempo para corrección suave
  static double calculateTempoAdjustment(double driftMs, int intervalMs) {
    if (intervalMs == 0) return 1.0;
    
    final adjustment = driftMs / intervalMs;
    // Limitar el ajuste a un máximo del 0.2%
    if (adjustment.abs() > maxTempoAdjustment) {
      return adjustment > 0 ? maxTempoAdjustment : -maxTempoAdjustment;
    }
    return adjustment;
  }

  /// Calcula el nuevo intervalo ajustado
  static int adjustInterval(int currentIntervalMs, double adjustmentFactor) {
    return (currentIntervalMs * (1.0 + adjustmentFactor)).round();
  }
}

enum CorrectionType {
  none,
  soft,
  hard,
}

