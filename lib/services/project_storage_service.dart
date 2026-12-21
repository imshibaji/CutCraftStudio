import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/timeline_models.dart';

class ProjectStorageService {
  static const String _storageKey = 'cutcraft_saved_projects_v1';

  Future<List<VideoProject>> loadProjects() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return [];

    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => VideoProject.fromJson(e as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.updatedAtIso.compareTo(a.updatedAtIso));
    } catch (_) {
      return [];
    }
  }

  Future<void> saveProject(VideoProject project) async {
    final projects = await loadProjects();
    final idx = projects.indexWhere((p) => p.id == project.id);
    if (idx >= 0) {
      projects[idx] = project;
    } else {
      projects.insert(0, project);
    }
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(projects.map((p) => p.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }

  Future<void> deleteProject(String projectId) async {
    final projects = await loadProjects()
      ..removeWhere((p) => p.id == projectId);
    final prefs = await SharedPreferences.getInstance();
    final encoded = jsonEncode(projects.map((p) => p.toJson()).toList());
    await prefs.setString(_storageKey, encoded);
  }
}
