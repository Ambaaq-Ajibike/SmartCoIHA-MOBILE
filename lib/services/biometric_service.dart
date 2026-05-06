import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

import 'storage_service.dart';

/// Handles device biometric approval using a biometric-protected consent secret.
///
/// Normal phone biometric APIs do not expose fingerprint templates. They only
/// return a local pass/fail result. This service uses that local biometric check
/// to protect a random consent secret stored in secure storage. The backend
/// compares the secret hash, while the device verifies the patient's biometric.
class BiometricService {
  final LocalAuthentication _localAuth = LocalAuthentication();
  final StorageService _storageService;

  BiometricService(this._storageService);

  Future<bool> isDeviceSupported() async {
    try {
      return await _localAuth.isDeviceSupported();
    } on PlatformException {
      return false;
    }
  }

  Future<bool> canAuthenticate() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      if (!isSupported) return false;

      final canCheck = await _localAuth.canCheckBiometrics;
      if (!canCheck) return false;

      final availableBiometrics = await _localAuth.getAvailableBiometrics();
      return availableBiometrics.isNotEmpty;
    } on PlatformException {
      return false;
    }
  }

  Future<List<BiometricType>> getAvailableBiometrics() async {
    try {
      return await _localAuth.getAvailableBiometrics();
    } on PlatformException {
      return [];
    }
  }

  Future<bool> authenticate({required String reason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          stickyAuth: true,
          biometricOnly: true,
        ),
      );
    } on PlatformException {
      return false;
    }
  }

  Future<String?> enrollBiometric({required String patientId}) async {
    final canAuth = await canAuthenticate();
    if (!canAuth) return null;

    final authenticated = await authenticate(
      reason: 'Confirm your fingerprint to register consent approval on this device',
    );
    if (!authenticated) return null;

    final random = Random.secure();
    final keyBytes = List<int>.generate(64, (_) => random.nextInt(256));
    final consentSecret = base64Encode(keyBytes);

    return consentSecret;
  }

  Future<void> saveEnrollmentSecret({
    required String patientId,
    required String consentSecret,
  }) async {
    await _storageService.saveBiometricConsentSecret(patientId, consentSecret);
  }

  Future<String?> authenticateAndGetKey({
    required String patientId,
    required String reason,
  }) async {
    final canAuth = await canAuthenticate();
    if (!canAuth) return null;

    final authenticated = await authenticate(reason: reason);
    if (!authenticated) return null;

    return await _storageService.getBiometricConsentSecret(patientId);
  }

  Future<bool> hasEnrolledKey(String patientId) async {
    final key = await _storageService.getBiometricConsentSecret(patientId);
    return key != null;
  }
}
