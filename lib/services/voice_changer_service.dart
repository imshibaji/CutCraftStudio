import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/timeline_models.dart';

class VoiceChangerPreset {
  const VoiceChangerPreset({
    required this.id,
    required this.name,
    required this.pitchSemitones,
    required this.modulationMix,
    required this.reverbMix,
    required this.echoMix,
    required this.eq60Hz,
    required this.eq3600Hz,
    this.isBuiltIn = false,
  });

  final String id;
  final String name;
  final double pitchSemitones; // -12.0 .. +12.0
  final double modulationMix; // 0.0 .. 1.0 (robot / alien ring-mod)
  final double reverbMix; // 0.0 .. 1.0
  final double echoMix; // 0.0 .. 1.0
  final double eq60Hz; // -12 .. +12
  final double eq3600Hz; // -12 .. +12
  final bool isBuiltIn;

  AudioDspConfig applyTo(AudioDspConfig base) => base.copyWith(
        pitchSemitones: pitchSemitones,
        modulationMix: modulationMix,
        reverbMix: reverbMix,
        echoMix: echoMix,
        eqPreset: 'custom',
        eq60Hz: eq60Hz,
        eq3600Hz: eq3600Hz,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'pitchSemitones': pitchSemitones,
        'modulationMix': modulationMix,
        'reverbMix': reverbMix,
        'echoMix': echoMix,
        'eq60Hz': eq60Hz,
        'eq3600Hz': eq3600Hz,
      };

  factory VoiceChangerPreset.fromJson(Map<String, dynamic> json) =>
      VoiceChangerPreset(
        id: (json['id'] as String?) ?? '',
        name: (json['name'] as String?) ?? 'Custom Preset',
        pitchSemitones: (json['pitchSemitones'] as num?)?.toDouble() ?? 0.0,
        modulationMix: (json['modulationMix'] as num?)?.toDouble() ?? 0.0,
        reverbMix: (json['reverbMix'] as num?)?.toDouble() ?? 0.0,
        echoMix: (json['echoMix'] as num?)?.toDouble() ?? 0.0,
        eq60Hz: (json['eq60Hz'] as num?)?.toDouble() ?? 0.0,
        eq3600Hz: (json['eq3600Hz'] as num?)?.toDouble() ?? 0.0,
      );

  /// Built-in Clownfish-style voice changer presets (100% offline DSP).
  static const List<VoiceChangerPreset> builtIn = [
    VoiceChangerPreset(
      id: 'natural',
      name: 'Original',
      pitchSemitones: 0.0,
      modulationMix: 0.0,
      reverbMix: 0.0,
      echoMix: 0.0,
      eq60Hz: 0.0,
      eq3600Hz: 0.0,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'male',
      name: 'Male Pitch',
      pitchSemitones: -4.0,
      modulationMix: 0.0,
      reverbMix: 0.05,
      echoMix: 0.0,
      eq60Hz: 4.0,
      eq3600Hz: -1.0,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'female',
      name: 'Female Pitch',
      pitchSemitones: 4.5,
      modulationMix: 0.0,
      reverbMix: 0.05,
      echoMix: 0.0,
      eq60Hz: -3.0,
      eq3600Hz: 3.5,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'baby',
      name: 'Baby Voice',
      pitchSemitones: 7.5,
      modulationMix: 0.0,
      reverbMix: 0.0,
      echoMix: 0.0,
      eq60Hz: -5.0,
      eq3600Hz: 4.0,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'helium',
      name: 'Helium',
      pitchSemitones: 10.5,
      modulationMix: 0.0,
      reverbMix: 0.0,
      echoMix: 0.0,
      eq60Hz: -6.0,
      eq3600Hz: 5.5,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'robot',
      name: 'Robot',
      pitchSemitones: -1.0,
      modulationMix: 0.85,
      reverbMix: 0.15,
      echoMix: 0.10,
      eq60Hz: -1.0,
      eq3600Hz: 4.0,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'alien',
      name: 'Alien',
      pitchSemitones: 3.0,
      modulationMix: 0.65,
      reverbMix: 0.45,
      echoMix: 0.35,
      eq60Hz: -2.0,
      eq3600Hz: 5.0,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'monster',
      name: 'Monster',
      pitchSemitones: -8.5,
      modulationMix: 0.35,
      reverbMix: 0.35,
      echoMix: 0.20,
      eq60Hz: 7.0,
      eq3600Hz: -3.0,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'cave',
      name: 'Cave',
      pitchSemitones: -1.0,
      modulationMix: 0.0,
      reverbMix: 0.80,
      echoMix: 0.55,
      eq60Hz: 3.0,
      eq3600Hz: -2.0,
      isBuiltIn: true,
    ),
    VoiceChangerPreset(
      id: 'radio',
      name: 'Radio',
      pitchSemitones: 0.0,
      modulationMix: 0.20,
      reverbMix: 0.0,
      echoMix: 0.0,
      eq60Hz: -8.0,
      eq3600Hz: 6.0,
      isBuiltIn: true,
    ),
  ];
}

/// Persists user-created custom Voice Changer presets locally via SharedPreferences.
class VoiceChangerService {
  VoiceChangerService._();

  static const String _storageKey = 'cutcraft_custom_voice_presets_v1';

  static Future<List<VoiceChangerPreset>> loadCustomPresets() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(VoiceChangerPreset.fromJson)
          .where((p) => p.id.isNotEmpty)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<void> saveCustomPreset(VoiceChangerPreset preset) async {
    final existing = List<VoiceChangerPreset>.from(await loadCustomPresets());
    existing.removeWhere((p) => p.id == preset.id || p.name == preset.name);
    existing.add(preset);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(existing.map((p) => p.toJson()).toList()),
    );
  }

  static Future<void> deleteCustomPreset(String id) async {
    final existing = List<VoiceChangerPreset>.from(await loadCustomPresets())
      ..removeWhere((p) => p.id == id);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(existing.map((p) => p.toJson()).toList()),
    );
  }
}
