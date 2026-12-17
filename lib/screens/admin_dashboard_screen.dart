import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/admin_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/paper_background.dart';
import '../widgets/paper_card.dart';
import '../widgets/user_avatar.dart';

/// Admin Management & Testing Dashboard — visible only when signed in with an
/// admin account (`app.isAdmin == true`).
class AdminDashboardScreen extends StatefulWidget {
  final bool isActive;
  const AdminDashboardScreen({super.key, this.isActive = true});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String? _selectedTestUserId;
  bool _busy = false;
  bool _loadedOnce = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isActive) {
        _loadData();
      }
    });
  }

  @override
  void didUpdateWidget(covariant AdminDashboardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && (!oldWidget.isActive || !_loadedOnce)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadData();
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    _loadedOnce = true;
    await context.read<AppState>().loadAdminOverview();
  }

  Future<void> _runAction(
    Future<void> Function() action, {
    required String successVi,
    required String successEn,
  }) async {
    final vi = context.read<AppState>().lang == Lang.vi;
    setState(() => _busy = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(vi ? successVi : successEn)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString())),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmDeleteUser(AdminUserRow u, bool vi) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          vi ? 'Xóa tài khoản @${u.username}?' : 'Delete @${u.username}?',
          style: AppText.serif(size: 18, color: AppColors.text),
        ),
        content: Text(
          vi
              ? 'Toàn bộ ghi nhận năng lượng, lịch sử AI và kết bạn của ${u.fullName} sẽ bị xóa vĩnh viễn.'
              : 'All check-ins, AI conversations, and friendships for ${u.fullName} will be permanently deleted.',
          style: AppText.sans(size: 13.5, color: AppColors.textSoft, height: 1.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(vi ? 'Hủy' : 'Cancel',
                style: AppText.sans(size: 13, color: AppColors.muted)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.pink),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(vi ? 'Xóa ngay' : 'Delete',
                style: AppText.sans(
                    size: 13, weight: FontWeight.w700, color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _runAction(
      () => context.read<AppState>().adminDeleteUser(u.id),
      successVi: 'Đã xóa tài khoản @${u.username}',
      successEn: 'Deleted @${u.username}',
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final vi = app.lang == Lang.vi;

    if (!app.isAdmin) {
      return PaperBackground(
        tint: const Color(0xFFF3EBF8),
        blob: AppColors.lavenderLight,
        child: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: PaperCard(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.admin_panel_settings_outlined,
                        size: 46, color: AppColors.lavender2),
                    const SizedBox(height: 12),
                    Text(
                      vi ? 'Chỉ dành cho Quản trị viên' : 'Admin Access Only',
                      style: AppText.serif(size: 20, color: AppColors.text),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    final overview = app.adminOverview;
    final stats = overview?.stats ?? const AdminStats();
    final auraDist = overview?.auraDistribution ?? const AdminAuraDistribution();
    final allUsers = overview?.users ?? const <AdminUserRow>[];
    final q = _searchQuery.trim().toLowerCase();
    final filteredUsers = q.isEmpty
        ? allUsers
        : allUsers
            .where((u) =>
                u.username.toLowerCase().contains(q) ||
                u.fullName.toLowerCase().contains(q) ||
                (u.email ?? '').toLowerCase().contains(q) ||
                u.friendCode.toLowerCase().contains(q))
            .toList();

    final validTargetId = allUsers.any((u) => u.id == _selectedTestUserId)
        ? _selectedTestUserId
        : app.user?.id;

    return PaperBackground(
      tint: const Color(0xFFF3EDF8),
      blob: AppColors.lavenderLight,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: _loadData,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: [
              // Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ADMIN CONSOLE · ENERGYUP',
                          style: AppText.sans(
                            size: 11,
                            weight: FontWeight.w700,
                            color: AppColors.lavender2,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          vi ? 'Dashboard Quản trị & Test' : 'Admin Dashboard & Test Lab',
                          style: AppText.serif(size: 25, color: AppColors.text),
                        ),
                        Text(
                          vi
                              ? 'Đang đăng nhập: @${app.user?.displayUsername ?? 'admin'} · Quản lý tài khoản & test mọi tính năng'
                              : 'Signed in as @${app.user?.displayUsername ?? 'admin'} · Manage users & test features',
                          style: AppText.sans(size: 12.8, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: (app.adminLoading || _busy) ? null : _loadData,
                    icon: app.adminLoading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 17),
                    label: Text(
                      vi ? 'Làm mới' : 'Refresh',
                      style: AppText.sans(size: 12.5, weight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              if (app.adminError != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.pink.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.pink.withOpacity(0.3)),
                  ),
                  child: Text(
                    app.adminError!,
                    style: AppText.sans(size: 12.5, color: AppColors.pink),
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // KPI Overview Grid
              _sectionTitle(
                vi ? 'TỔNG QUAN HỆ THỐNG (MONGODB LIVE)' : 'SYSTEM OVERVIEW (LIVE)',
                AppColors.lavender2,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _kpiCard(
                    icon: Icons.people_outline_rounded,
                    color: AppColors.lavender2,
                    label: vi ? 'Người dùng' : 'Users',
                    value: '${stats.totalUsers}',
                    sub: vi
                        ? '${stats.verifiedUsers} xác thực · ${stats.adminUsers} admin'
                        : '${stats.verifiedUsers} verified · ${stats.adminUsers} admin',
                  ),
                  _kpiCard(
                    icon: Icons.bolt_rounded,
                    color: AppColors.teal,
                    label: vi ? 'Ghi nhận năng lượng' : 'Check-ins',
                    value: '${stats.totalCheckIns}',
                    sub: vi
                        ? 'Hôm nay: ${stats.todayCheckIns} · TB: ${stats.avgScoreToday > 0 ? stats.avgScoreToday : stats.avgScoreAll}'
                        : 'Today: ${stats.todayCheckIns} · Avg: ${stats.avgScoreToday > 0 ? stats.avgScoreToday : stats.avgScoreAll}',
                  ),
                  _kpiCard(
                    icon: Icons.smart_toy_outlined,
                    color: AppColors.gold,
                    label: vi ? 'Hội thoại AI' : 'AI Chats',
                    value: '${stats.totalConversations}',
                    sub: vi ? 'Đã đồng bộ cloud' : 'Synced on cloud',
                  ),
                  _kpiCard(
                    icon: Icons.pets_rounded,
                    color: AppColors.pink,
                    label: vi ? 'Xã hội & Pet' : 'Social & Pets',
                    value: '${stats.totalFriendships} / ${stats.totalPetGroups}',
                    sub: vi
                        ? 'Bạn bè / Nhóm Pet · ${stats.totalEncouragements} cổ vũ'
                        : 'Friends / Groups · ${stats.totalEncouragements} cheers',
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Aura Distribution Summary
              PaperCard(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vi ? 'PHÂN BỐ BẬC HÀO QUANG' : 'AURA TIER DISTRIBUTION',
                      style: AppText.sans(
                        size: 10.8,
                        weight: FontWeight.w700,
                        color: AppColors.lavender,
                        letterSpacing: 0.9,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _tierPill('<200', auraDist.under200, AppColors.muted),
                        _tierPill('200+', auraDist.tier200, const Color(0xFF5E9E72)),
                        _tierPill('350+', auraDist.tier350, const Color(0xFF4FA3D1)),
                        _tierPill('500+', auraDist.tier500, const Color(0xFFE59A1A)),
                        _tierPill('700+', auraDist.tier700, const Color(0xFF9C78C4)),
                        _tierPill('1000 ★', auraDist.tier1000, const Color(0xFFD4941E)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Admin Test Lab
              _sectionTitle(
                vi ? 'PHÒNG TEST NHANH (ADMIN TEST LAB)' : 'ADMIN TEST LAB',
                AppColors.teal,
              ),
              const SizedBox(height: 8),
              PaperCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vi
                          ? 'Đặt nhanh điểm năng lượng hôm nay để kiểm thử Hào quang (200+ → 1000), Bong bóng Chibi 3D và Pet 220+:'
                          : 'Set today’s energy score instantly to test Aura frames (200+ → 1000), 3D Chibi bubbles, and 220+ Pets:',
                      style: AppText.sans(size: 12.6, color: AppColors.textSoft, height: 1.45),
                    ),
                    const SizedBox(height: 12),
                    if (allUsers.isNotEmpty) ...[
                      DropdownButtonFormField<String>(
                        value: validTargetId,
                        decoration: InputDecoration(
                          labelText: vi ? 'Tài khoản cần test' : 'Target account',
                          filled: true,
                          fillColor: AppColors.canvas,
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        items: allUsers.map((u) {
                          return DropdownMenuItem<String>(
                            value: u.id,
                            child: Text(
                              '@${u.username} — ${u.fullName}${u.id == app.user?.id ? (vi ? ' (Bạn)' : ' (You)') : ''}',
                              overflow: TextOverflow.ellipsis,
                              style: AppText.sans(size: 13, color: AppColors.text),
                            ),
                          );
                        }).toList(),
                        onChanged: (v) => setState(() => _selectedTestUserId = v),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _testScoreBtn(100, vi ? '100 (Thấp)' : '100 (Low)',
                            AppColors.pink, validTargetId),
                        _testScoreBtn(200, '200+', const Color(0xFF5E9E72), validTargetId),
                        _testScoreBtn(350, '350+', const Color(0xFF4FA3D1), validTargetId),
                        _testScoreBtn(500, '500+', const Color(0xFFE59A1A), validTargetId),
                        _testScoreBtn(700, '700+', const Color(0xFF9C78C4), validTargetId),
                        _testScoreBtn(1000, vi ? '1000 (Đỉnh cao)' : '1000 (Pinnacle)',
                            const Color(0xFFD4941E), validTargetId),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Divider(color: AppColors.lavender.withOpacity(0.16), height: 1),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.teal,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _busy
                            ? null
                            : () => _runAction(
                                  () => context.read<AppState>().adminSeedDemoData(),
                                  successVi:
                                      'Đã tạo 2 bạn demo (@linh_sunny 700+, @minh_chill 150) & nhóm Pet 3 người! Vào tab Bạn bè để test ngay.',
                                  successEn:
                                      'Seeded 2 demo friends (@linh_sunny 700+, @minh_chill 150) & a 3-member Pet group!',
                                ),
                        icon: const Icon(Icons.auto_fix_high_rounded, size: 18),
                        label: Text(
                          vi
                              ? 'Tạo nhanh Bạn bè Demo & Nhóm Pet để Test'
                              : 'Seed Demo Friends & Group Pet for Testing',
                          style: AppText.sans(
                              size: 13, weight: FontWeight.w700, color: Colors.white),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // User Management
              _sectionTitle(
                vi
                    ? 'QUẢN LÝ NGƯỜI DÙNG (${filteredUsers.length}/${allUsers.length})'
                    : 'USER MANAGEMENT (${filteredUsers.length}/${allUsers.length})',
                AppColors.lavender,
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _searchQuery = v),
                style: AppText.sans(size: 13.5, color: AppColors.text),
                decoration: InputDecoration(
                  hintText: vi
                      ? 'Tìm theo username, họ tên, email hoặc ID kết bạn...'
                      : 'Search by username, full name, email, or Friend ID...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 19),
                  suffixIcon: _searchQuery.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchCtrl.clear();
                            setState(() => _searchQuery = '');
                          },
                        )
                      : null,
                  filled: true,
                  fillColor: AppColors.paper,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        BorderSide(color: AppColors.lavender.withOpacity(0.22)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              if (filteredUsers.isEmpty)
                PaperCard(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    vi ? 'Chưa có người dùng phù hợp.' : 'No matching users found.',
                    textAlign: TextAlign.center,
                    style: AppText.sans(size: 13, color: AppColors.muted),
                  ),
                )
              else
                ...filteredUsers.map((u) => _buildUserRow(u, app, vi)),

              // Pet Groups overview
              if ((overview?.petGroups ?? const []).isNotEmpty) ...[
                const SizedBox(height: 18),
                _sectionTitle(
                  vi
                      ? 'NHÓM NUÔI PET (${overview!.petGroups.length})'
                      : 'CO-PET GROUPS (${overview!.petGroups.length})',
                  AppColors.gold,
                ),
                const SizedBox(height: 8),
                ...overview.petGroups.map((g) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: PaperCard(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: AppColors.gold.withOpacity(0.14),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Icon(Icons.pets_rounded,
                                  size: 18, color: AppColors.gold),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${g.name} (${g.memberCount}/10)',
                                    style: AppText.sans(
                                      size: 13.5,
                                      weight: FontWeight.w700,
                                      color: AppColors.text,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    g.members.map((m) => '@$m').join(' · '),
                                    style: AppText.sans(
                                        size: 11.5, color: AppColors.muted),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '${g.xp} XP',
                                  style: AppText.sans(
                                    size: 13,
                                    weight: FontWeight.w800,
                                    color: AppColors.teal,
                                  ),
                                ),
                                Text(
                                  vi ? '${g.dualFedDays} ngày 220+' : '${g.dualFedDays}d 220+',
                                  style: AppText.sans(
                                      size: 10.5, color: AppColors.muted),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildUserRow(AdminUserRow u, AppState app, bool vi) {
    final isSelf = u.id == app.user?.id;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: PaperCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                UserAvatar(
                  avatarDataUrl: u.avatar,
                  fallbackName: u.username,
                  size: 42,
                  energyScore: u.displayScore,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '@${u.username}',
                            style: AppText.sans(
                              size: 14,
                              weight: FontWeight.w800,
                              color: AppColors.text,
                            ),
                          ),
                          _smallBadge(
                            u.isAdmin ? 'ADMIN' : 'USER',
                            u.isAdmin ? AppColors.lavender2 : AppColors.teal,
                          ),
                          _smallBadge(
                            u.emailVerified || u.phoneVerified
                                ? (vi ? 'Đã xác thực' : 'Verified')
                                : (vi ? 'Chưa xác thực' : 'Unverified'),
                            u.emailVerified || u.phoneVerified
                                ? AppColors.teal
                                : AppColors.pink,
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${u.fullName} · ${u.email ?? u.phone ?? '—'} · ${u.friendCode}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.sans(size: 11.6, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      u.displayScore != null ? '${u.displayScore}' : '—',
                      style: AppText.serif(
                        size: 20,
                        weight: FontWeight.w700,
                        color: AppColors.lavender,
                      ),
                    ),
                    Text(
                      vi ? '${u.totalCheckIns} lần' : '${u.totalCheckIns} logs',
                      style: AppText.sans(size: 10.5, color: AppColors.muted),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (!u.emailVerified)
                  _actionChip(
                    icon: Icons.verified_user_outlined,
                    label: vi ? 'Xác thực nhanh' : 'Verify',
                    color: AppColors.teal,
                    onTap: _busy
                        ? null
                        : () => _runAction(
                              () => app.adminUpdateUser(u.id, emailVerified: true),
                              successVi: 'Đã xác thực tài khoản @${u.username}',
                              successEn: 'Verified @${u.username}',
                            ),
                  ),
                _actionChip(
                  icon: Icons.workspace_premium_rounded,
                  label: 'Test 1000',
                  color: const Color(0xFFD4941E),
                  onTap: _busy
                      ? null
                      : () => _runAction(
                            () => app.adminSetTestScore(userId: u.id, score: 1000),
                            successVi: 'Đã đặt điểm 1000 (Đỉnh cao) cho @${u.username}',
                            successEn: 'Set score 1000 for @${u.username}',
                          ),
                ),
                _actionChip(
                  icon: Icons.trending_down_rounded,
                  label: 'Test 150',
                  color: AppColors.pink,
                  onTap: _busy
                      ? null
                      : () => _runAction(
                            () => app.adminSetTestScore(userId: u.id, score: 150),
                            successVi: 'Đã đặt điểm 150 (Thấp) cho @${u.username}',
                            successEn: 'Set score 150 for @${u.username}',
                          ),
                ),
                if (!isSelf)
                  _actionChip(
                    icon: Icons.admin_panel_settings_outlined,
                    label: u.isAdmin
                        ? (vi ? 'Hạ xuống User' : 'Make User')
                        : (vi ? 'Cấp quyền Admin' : 'Make Admin'),
                    color: AppColors.lavender2,
                    onTap: _busy
                        ? null
                        : () => _runAction(
                              () => app.adminUpdateUser(
                                u.id,
                                role: u.isAdmin ? 'user' : 'admin',
                              ),
                              successVi:
                                  'Đã cập nhật quyền cho @${u.username}',
                              successEn: 'Updated role for @${u.username}',
                            ),
                  ),
                if (!isSelf)
                  _actionChip(
                    icon: Icons.delete_outline_rounded,
                    label: vi ? 'Xóa' : 'Delete',
                    color: AppColors.pink,
                    onTap: _busy ? null : () => _confirmDeleteUser(u, vi),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _testScoreBtn(int score, String label, Color color, String? targetId) {
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        foregroundColor: color,
        side: BorderSide(color: color.withOpacity(0.45)),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      onPressed: _busy
          ? null
          : () => _runAction(
                () => context.read<AppState>().adminSetTestScore(
                      userId: targetId,
                      score: score,
                    ),
                successVi: 'Đã đặt điểm test hôm nay thành $score!',
                successEn: 'Set today’s test score to $score!',
              ),
      child: Text(
        label,
        style: AppText.sans(size: 12.2, weight: FontWeight.w700, color: color),
      ),
    );
  }

  Widget _kpiCard({
    required IconData icon,
    required Color color,
    required String label,
    required String value,
    required String sub,
  }) {
    return SizedBox(
      width: 210,
      child: PaperCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, size: 17, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.sans(
                        size: 12, weight: FontWeight.w600, color: AppColors.muted),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: AppText.serif(
                  size: 24, weight: FontWeight.w700, color: AppColors.text),
            ),
            const SizedBox(height: 2),
            Text(
              sub,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(size: 11, color: AppColors.muted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tierPill(String label, int count, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withOpacity(0.28)),
        ),
        child: Text(
          '$label: $count',
          style: AppText.sans(size: 11.8, weight: FontWeight.w700, color: color),
        ),
      );

  Widget _smallBadge(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          text,
          style: AppText.sans(size: 10, weight: FontWeight.w700, color: color),
        ),
      );

  Widget _actionChip({
    required IconData icon,
    required String label,
    required Color color,
    VoidCallback? onTap,
  }) =>
      InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            color: color.withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: color.withOpacity(0.32)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 13.5, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: AppText.sans(size: 11.4, weight: FontWeight.w700, color: color),
              ),
            ],
          ),
        ),
      );

  Widget _sectionTitle(String text, Color color) => Text(
        text,
        style: AppText.sans(
          size: 11,
          weight: FontWeight.w700,
          color: color,
          letterSpacing: 1.0,
        ),
      );
}
