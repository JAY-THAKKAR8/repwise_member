import 'package:flutter/foundation.dart';

class StaffGym {
  final String name;
  StaffGym({required this.name});
  factory StaffGym.fromJson(Map<String, dynamic> j) => StaffGym(name: j['name'] ?? '');
}

class StaffUser {
  final String userId;
  final String name;
  final String email;
  final String role;
  StaffUser({required this.userId, required this.name, required this.email, required this.role});
  factory StaffUser.fromJson(Map<String, dynamic> j) =>
      StaffUser(userId: j['userId'] ?? '', name: j['name'] ?? '', email: j['email'] ?? '', role: j['role'] ?? '');
}

class StaffBranch {
  final String branchId;
  final String name;
  StaffBranch({required this.branchId, required this.name});
  factory StaffBranch.fromJson(Map<String, dynamic> j) => StaffBranch(branchId: j['branchId'] ?? j['_id'] ?? '', name: j['name'] ?? '');
}

/// In-memory staff session, hydrated from `GET /auth/me` right after login (or on
/// splash, when a stored token is still valid). UI gates on `perms`, not on `role`
/// directly — mirrors the web app's `can(perm)` pattern.
class StaffSession {
  StaffSession._();
  static final StaffSession instance = StaffSession._();

  StaffUser? user;
  StaffGym? gym;
  Set<String> perms = {};
  List<StaffBranch> branches = [];
  ValueNotifier<String?> selectedBranchId = ValueNotifier<String?>(null);

  bool can(String perm) => perms.contains(perm);

  void hydrate(Map<String, dynamic> me) {
    user = StaffUser.fromJson((me['user'] as Map?)?.cast<String, dynamic>() ?? {});
    gym = StaffGym.fromJson((me['gym'] as Map?)?.cast<String, dynamic>() ?? {});
    perms = ((me['perms'] as List?) ?? []).map((e) => e.toString()).toSet();
    branches = ((me['branches'] as List?) ?? []).map((e) => StaffBranch.fromJson((e as Map).cast<String, dynamic>())).toList();
    selectedBranchId.value = branches.length == 1 ? branches.first.branchId : null;
  }

  void clear() {
    user = null;
    gym = null;
    perms = {};
    branches = [];
    selectedBranchId.value = null;
  }
}
