/// Non-web stub for checking the Face AI resting baseline stored in browser localStorage.
class FaceBaselineStorage {
  static const String storageKey = 'energyup.faceBaseline.v1';

  static bool hasSavedBaseline() => false;

  static void clearBaseline() {}
}
