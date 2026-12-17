import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/achievement.dart';
import '../models/check_in.dart';
import '../models/friend_profile.dart';
import '../models/hawkins.dart';
import '../services/api_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/halo_profile_hover_card.dart';
import '../widgets/paper_background.dart';
import '../widgets/shared_energy_pet_card.dart';
import '../widgets/user_avatar.dart';

class FriendsScreen extends StatefulWidget {
  final bool isActive;
  const FriendsScreen({super.key, this.isActive = true});

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  List<FriendProfile> _searchResults = const [];
  bool _searching = false;
  bool _hasSearched = false;
  String? _searchError;
  String? _busyId;
  int _selectedPetFriendIdx = 0;
  bool _petBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final app = context.read<AppState>();
      if (app.isAuthenticated && app.friends.isEmpty && !app.friendsLoading) {
        unawaited(app.loadFriends());
      }
    });
  }

  @override
  void didUpdateWidget(covariant FriendsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final app = context.read<AppState>();
        if (app.isAuthenticated) {
          unawaited(app.loadFriends());
        }
      });
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _runSearch() async {
    final q = _searchCtrl.text.trim();
    if (q.isEmpty) {
      setState(() {
        _searchResults = const [];
        _hasSearched = false;
        _searchError = null;
      });
      return;
    }
    setState(() {
      _searching = true;
      _searchError = null;
      _hasSearched = true;
    });
    try {
      final results =
          await context.read<AppState>().searchUsersForFriend(q);
      if (!mounted) return;
      setState(() {
        _searchResults = results;
        _searching = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      final vi = context.read<AppState>().lang == Lang.vi;
      setState(() {
        _searchError = _localizeFriendError(e.message, vi, statusCode: e.statusCode);
        _searching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _searchError = e.toString();
        _searching = false;
      });
    }
  }

  String _localizeFriendError(String raw, bool vi, {int? statusCode}) {
    final low = raw.toLowerCase();
    if (statusCode == 404 && (low == 'not found' || low == 'not found.')) {
      return vi
          ? 'Máy chủ API hiện tại chưa cập nhật tính năng Bạn bè (404). Hãy chuyển URL máy chủ sang Render/Vercel trong Cài đặt.'
          : 'Current API server is missing the Friends endpoints (404). Update the Server URL to Vercel/Render in Settings.';
    }
    if (low.contains('user not found')) {
      return vi
          ? 'Không tìm thấy tài khoản với ID hoặc Email này. Hãy kiểm tra lại hoặc mời bạn ấy đăng ký EnergyUp!'
          : 'No EnergyUp account found with that ID or email.';
    }
    if (low.contains('yourself')) {
      return vi
          ? 'Đây là ID/Email tài khoản của chính bạn.'
          : 'You cannot add your own account.';
    }
    if (low.contains('already friends')) {
      return vi ? 'Hai bạn đã là bạn bè rồi!' : 'You are already friends!';
    }
    if (low.contains('already sent')) {
      return vi
          ? 'Bạn đã gửi lời mời kết bạn cho người này rồi.'
          : 'Friend request already sent.';
    }
    return raw;
  }

  Future<void> _sendRequest({
    String? targetUserId,
    String? identifier,
  }) async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    final cleanIdentifier = identifier?.trim();
    if (targetUserId == null &&
        (cleanIdentifier == null || cleanIdentifier.isEmpty)) {
      setState(() {
        _searchError = vi
            ? 'Hãy nhập ID bạn bè (VD: EU-A1B2C3) hoặc Email trước.'
            : 'Please enter a Friend ID or email first.';
      });
      return;
    }
    final key = targetUserId ?? cleanIdentifier ?? '';
    setState(() {
      _busyId = key;
      _searchError = null;
    });
    try {
      final status = await app.sendFriendRequest(
        targetUserId: targetUserId,
        identifier: cleanIdentifier,
      );
      if (!mounted) return;
      if (cleanIdentifier != null) {
        _searchCtrl.clear();
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'accepted'
                ? (vi ? 'Hai bạn đã trở thành bạn bè!' : 'You are now friends!')
                : (vi ? 'Đã gửi lời mời kết bạn!' : 'Friend request sent!'),
          ),
        ),
      );
      if (_hasSearched) {
        await _runSearch();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      final msg = _localizeFriendError(e.message, vi, statusCode: e.statusCode);
      setState(() => _searchError = msg);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _respond(String friendshipId, bool accept) async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    setState(() => _busyId = friendshipId);
    try {
      await app.respondToFriendRequest(
        friendshipId: friendshipId,
        accept: accept,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            accept
                ? (vi ? 'Đã chấp nhận lời mời kết bạn!' : 'Friend request accepted!')
                : (vi ? 'Đã gỡ lời mời kết bạn.' : 'Friend request declined.'),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _sendEncouragement(
    FriendProfile friend,
    String kind,
  ) async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    setState(() => _busyId = 'enc_${friend.id}_$kind');
    try {
      final created = await app.encourageFriend(friend: friend, kind: kind);
      if (!mounted) return;
      final preview = created?.message ??
          AppState.buildLifeLovingEncouragement(
            friendUsername: friend.username,
            friendName: friend.name,
            friendFirstName: friend.firstName,
            kind: kind,
            vi: vi,
            score: friend.displayScore,
          );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 4),
          content: Text(
            vi
                ? 'Đã gửi lời ${kind == 'comfort' ? 'an ủi' : 'cổ vũ'} tới ${friend.callName}: “$preview”'
                : 'Sent ${kind == 'comfort' ? 'comfort' : 'cheer'} to ${friend.callName}: "$preview"',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  Future<void> _nurturePet(FriendProfile friend) async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    setState(() => _petBusy = true);
    try {
      final res = await app.nurtureSharedPet(friendUserId: friend.id);
      if (!mounted || res == null) return;
      final msg = vi ? res.messageVi : res.messageEn;
      if (msg.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _petBusy = false);
    }
  }

  Future<void> _renamePetDialog(FriendProfile friend, bool vi) async {
    final ctrl = TextEditingController(text: friend.pet?.name ?? 'Mầm Nắng');
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          vi ? 'Đặt tên Pet năng lượng chung' : 'Name Shared Energy Pet',
          style: AppText.serif(size: 19, color: AppColors.text),
        ),
        content: TextField(
          controller: ctrl,
          maxLength: 32,
          decoration: InputDecoration(
            hintText: vi ? 'VD: Mầm Nắng, Lumi...' : 'e.g. Lumi, Sunny...',
            filled: true,
            fillColor: AppColors.canvas,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(vi ? 'Hủy' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(vi ? 'Lưu tên' : 'Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (nextName == null || nextName.length < 2 || !mounted) return;
    setState(() => _petBusy = true);
    try {
      await context.read<AppState>().nurtureSharedPet(
            friendUserId: friend.id,
            petName: nextName,
            renameOnly: true,
          );
    } finally {
      if (mounted) setState(() => _petBusy = false);
    }
  }

  Future<void> _nurturePetGroup(GroupEnergyPet group) async {
    final app = context.read<AppState>();
    final vi = app.lang == Lang.vi;
    setState(() => _petBusy = true);
    try {
      final res = await app.nurturePetGroup(groupId: group.id);
      if (!mounted || res == null) return;
      final msg = vi ? res.messageVi : res.messageEn;
      if (msg.isNotEmpty) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(msg)));
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _petBusy = false);
    }
  }

  Future<void> _renamePetGroupDialog(GroupEnergyPet group, bool vi) async {
    final ctrl = TextEditingController(text: group.name);
    final nextName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.paper,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          vi ? 'Đổi tên Pet nhóm' : 'Rename Group Pet',
          style: AppText.serif(size: 19, color: AppColors.text),
        ),
        content: TextField(
          controller: ctrl,
          maxLength: 32,
          decoration: InputDecoration(
            hintText: vi ? 'VD: Mầm Nắng, Lumi...' : 'e.g. Lumi, Sunny...',
            filled: true,
            fillColor: AppColors.canvas,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(vi ? 'Hủy' : 'Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(vi ? 'Lưu tên' : 'Save'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (nextName == null || nextName.length < 2 || !mounted) return;
    setState(() => _petBusy = true);
    try {
      await context.read<AppState>().nurturePetGroup(
            groupId: group.id,
            petName: nextName,
            renameOnly: true,
          );
    } finally {
      if (mounted) setState(() => _petBusy = false);
    }
  }

  Future<void> _showInvitePetMembersModal({
    required FriendProfile? seedFriend,
    required GroupEnergyPet? existingGroup,
    required bool vi,
  }) async {
    final app = context.read<AppState>();
    final alreadyIds = existingGroup != null
        ? existingGroup.members.map((m) => m.id).toSet()
        : {
            if (app.user != null) app.user!.id,
            if (seedFriend != null) seedFriend.id,
          };
    final currentCount = existingGroup != null
        ? existingGroup.members.length
        : (seedFriend != null ? 2 : 1);
    final maxCanSelect = (10 - currentCount).clamp(0, 9);

    final eligible = app.friends
        .where((f) => !alreadyIds.contains(f.id))
        .toList();

    if (eligible.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            vi
                ? 'Hãy kết bạn thêm người mới để mời vào cùng nuôi Pet (tối thiểu 2, tối đa 10 người)!'
                : 'Add more friends first to invite them into this Pet (2–10 members)!',
          ),
        ),
      );
      return;
    }

    final selected = <String>{};
    final picked = await showDialog<List<String>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final totalAfter = currentCount + selected.length;
          final validCount = totalAfter >= 2 && totalAfter <= 10 && selected.isNotEmpty;
          return AlertDialog(
            backgroundColor: AppColors.paper,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            title: Text(
              vi
                  ? 'Mời bạn cùng nuôi Pet ($currentCount/10)'
                  : 'Invite Friends to Co-Pet ($currentCount/10)',
              style: AppText.serif(size: 18.5, color: AppColors.text),
            ),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    vi
                        ? 'Chọn thêm tối đa $maxCanSelect bạn bè (tổng cộng tối thiểu 2, tối đa 10 người cùng chăm Pet chuẩn 220+).'
                        : 'Select up to $maxCanSelect friend(s) (minimum 2, maximum 10 total members).',
                    style: AppText.sans(size: 12, color: AppColors.muted),
                  ),
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: eligible.length,
                      itemBuilder: (_, idx) {
                        final f = eligible[idx];
                        final checked = selected.contains(f.id);
                        return CheckboxListTile(
                          value: checked,
                          activeColor: AppColors.teal,
                          contentPadding: EdgeInsets.zero,
                          secondary: UserAvatar(
                            avatarDataUrl: f.avatar,
                            fallbackName: f.name,
                            size: 36,
                            energyScore: f.displayScore,
                            showAuraFrame: false,
                          ),
                          title: Text(
                            f.name,
                            style: AppText.sans(
                                size: 13,
                                weight: FontWeight.w600,
                                color: AppColors.text),
                          ),
                          subtitle: Text(
                            f.displayScore != null
                                ? '${f.friendCode} · ${f.displayScore}'
                                : f.friendCode,
                            style: AppText.sans(
                                size: 11, color: AppColors.muted),
                          ),
                          onChanged: (val) {
                            setModalState(() {
                              if (val == true) {
                                if (selected.length < maxCanSelect) {
                                  selected.add(f.id);
                                }
                              } else {
                                selected.remove(f.id);
                              }
                            });
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: Text(vi ? 'Hủy' : 'Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: AppColors.teal),
                onPressed: validCount
                    ? () => Navigator.of(ctx).pop(selected.toList())
                    : null,
                child: Text(
                  vi
                      ? 'Thêm (${selected.length})'
                      : 'Add (${selected.length})',
                ),
              ),
            ],
          );
        },
      ),
    );

    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() => _petBusy = true);
    try {
      if (existingGroup != null) {
        await app.addMembersToPetGroup(
          groupId: existingGroup.id,
          memberUserIds: picked,
        );
      } else {
        final memberIds = [
          if (seedFriend != null) seedFriend.id,
          ...picked,
        ];
        await app.createPetGroup(
          memberUserIds: memberIds,
          name: seedFriend?.pet?.name,
          seedFriendUserId: seedFriend?.id,
        );
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            vi
                ? 'Đã thêm ${picked.length} bạn vào cùng nuôi Pet!'
                : 'Added ${picked.length} friend(s) to your Pet!',
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _petBusy = false);
    }
  }

  void _showFriendDetailSheet(FriendProfile friend, bool vi, Strings s) {
    final score = friend.displayScore;
    final aura = AuraFrameSpec.forScore(score);
    final level = score != null && score > 0 ? getLevelForScore(score) : null;
    final lowEnergy = friend.isLowEnergy;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => Container(
        decoration: const BoxDecoration(
          color: AppColors.paper,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(22, 16, 22, 26),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.muted2.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 18),
                UserAvatar(
                  avatarDataUrl: friend.avatar,
                  fallbackName: friend.name,
                  size: 84,
                  energyScore: score,
                ),
              const SizedBox(height: 12),
              Text(
                friend.name,
                style: AppText.serif(size: 22, color: AppColors.text),
              ),
              if (friend.friendCode.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(
                  friend.friendCode,
                  style: AppText.sans(
                    size: 12,
                    weight: FontWeight.w600,
                    color: AppColors.muted,
                  ),
                ),
              ],
              if (aura != null) ...[
                const SizedBox(height: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    color: aura.glowColor.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                    border:
                        Border.all(color: aura.glowColor.withOpacity(0.38)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(aura.icon, size: 14, color: aura.glowColor),
                      const SizedBox(width: 6),
                      Text(
                        vi ? aura.labelVi : aura.labelEn,
                        style: AppText.sans(
                          size: 12,
                          weight: FontWeight.w700,
                          color: aura.glowColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _statBox(
                      label: vi ? 'Điểm hiện tại' : 'Current score',
                      value: score != null && score > 0 ? '$score' : '—',
                      sub: level != null ? s.levelName(level.name) : '',
                      color: aura?.glowColor ?? AppColors.teal,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statBox(
                      label: vi ? 'Điểm cao nhất' : 'Best score',
                      value: friend.bestScore != null
                          ? '${friend.bestScore}'
                          : '—',
                      sub: friend.latestEmotion != null
                          ? s.emotionLabel(friend.latestEmotion!)
                          : '',
                      color: AppColors.gold,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _statBox(
                      label: vi ? 'Chuỗi ngày' : 'Streak',
                      value: '${friend.streak}',
                      sub: '${friend.totalCheckIns} ${vi ? 'lần' : 'logs'}',
                      color: AppColors.lavender,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Builder(builder: (_) {
                final unlocked = EnergyAchievement.evaluate(
                  totalCheckIns: friend.totalCheckIns,
                  streak: friend.streak,
                  bestScore: friend.scoreHidden
                      ? 0
                      : (friend.bestScore ?? score ?? 0),
                ).where((a) => a.unlocked).toList();
                if (unlocked.isEmpty) return const SizedBox.shrink();
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        vi ? 'Thành tựu nổi bật' : 'Achievements',
                        style: AppText.sans(
                          size: 11.5,
                          weight: FontWeight.w700,
                          color: AppColors.muted,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: unlocked
                          .map(
                            (a) => Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 9, vertical: 5),
                              decoration: BoxDecoration(
                                color: a.color.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: a.color.withOpacity(0.28)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(a.icon, size: 13, color: a.color),
                                  const SizedBox(width: 4),
                                  Text(
                                    vi ? a.titleVi : a.titleEn,
                                    style: AppText.sans(
                                      size: 11,
                                      weight: FontWeight.w600,
                                      color: a.color,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 16),
                  ],
                );
              }),
              SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (lowEnergy) ...[
                      Container(
                        padding: const EdgeInsets.all(11),
                        margin: const EdgeInsets.only(bottom: 10),
                        decoration: BoxDecoration(
                          color: AppColors.pink.withOpacity(0.11),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                              color: AppColors.pink.withOpacity(0.32)),
                        ),
                        child: Text(
                          vi
                              ? '${friend.name} đang ở mức năng lượng thấp ($score). Hãy bấm An ủi hoặc Cổ vũ để gửi ngay 1–2 câu khích lệ, yêu đời nhé!'
                              : '${friend.name} has low energy ($score) right now. Tap Comfort or Cheer to send uplifting words!',
                          style: AppText.sans(
                            size: 12,
                            color: AppColors.textSoft,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.teal,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _sendEncouragement(friend, 'cheer');
                            },
                            icon: const Icon(Icons.celebration_rounded,
                                size: 18, color: Colors.white),
                            label: Text(
                              vi ? 'Cổ vũ' : 'Cheer',
                              style: AppText.sans(
                                size: 13.5,
                                weight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.pink,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            onPressed: () {
                              Navigator.of(ctx).pop();
                              _sendEncouragement(friend, 'comfort');
                            },
                            icon: const Icon(Icons.favorite_rounded,
                                size: 18, color: Colors.white),
                            label: Text(
                              vi ? 'An ủi' : 'Comfort',
                              style: AppText.sans(
                                size: 13.5,
                                weight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.pink,
                        side: BorderSide(color: AppColors.pink.withOpacity(0.4)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await context.read<AppState>().removeFriend(friend.id);
                      },
                      icon: const Icon(Icons.person_remove_outlined, size: 18),
                      label: Text(
                        vi ? 'Hủy kết bạn' : 'Remove friend',
                        style: AppText.sans(
                          size: 13.5,
                          weight: FontWeight.w600,
                          color: AppColors.pink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statBox({
    required String label,
    required String value,
    required String sub,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.canvas.withOpacity(0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.22)),
      ),
      child: Column(
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: AppText.sans(size: 10.5, color: AppColors.muted),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: AppText.serif(
              size: 21,
              weight: FontWeight.w700,
              color: color,
            ),
          ),
          if (sub.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              sub,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(size: 10.5, color: AppColors.textSoft),
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = app.lang == Lang.vi;
    final todayCheckIns = app.todayCheckIns;
    final todayAvg = getDailyEnergy(todayCheckIns);
    final myScore = todayCheckIns.isNotEmpty
        ? (todayAvg > 0 ? todayAvg : todayCheckIns.last.score)
        : (app.checkIns.isNotEmpty ? app.checkIns.last.score : null);
    final myAura = AuraFrameSpec.forScore(myScore);
    final myName = app.user?.name.isNotEmpty == true
        ? app.user!.name
        : (vi ? 'Bạn đồng hành (Khách)' : 'Guest Companion');
    final myCode = app.user?.shareFriendCode ?? 'EU-GUEST1';

    return PaperBackground(
      tint: const Color(0xFFEAF2EC),
      blob: AppColors.lavenderLight,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            MediaQuery.sizeOf(context).width < 600 ? 16 : 20,
            16,
            MediaQuery.sizeOf(context).width < 600 ? 16 : 20,
            28 + MediaQuery.paddingOf(context).bottom,
          ),
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        vi ? 'CỘNG ĐỒNG NĂNG LƯỢNG' : 'ENERGY CIRCLE',
                        style: AppText.sans(
                          size: 11,
                          color: AppColors.teal,
                          letterSpacing: 1.2,
                          weight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        s.navFriends,
                        style: AppText.serif(size: 26, color: AppColors.text),
                      ),
                      Text(
                        vi
                            ? 'Kết nối bạn bè, xem điểm năng lượng và nhận khung Aura khi đạt điểm cao'
                            : 'Add friends, share energy scores, and unlock glowing Aura Frames',
                        style: AppText.sans(size: 13.5, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                if (app.isAuthenticated)
                  IconButton(
                    tooltip: vi ? 'Làm mới' : 'Refresh',
                    onPressed:
                        app.friendsLoading ? null : () => app.loadFriends(),
                    icon: app.friendsLoading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: AppColors.teal,
                            ),
                          )
                        : const Icon(Icons.refresh_rounded,
                            color: AppColors.teal),
                  ),
              ],
            ),
            const SizedBox(height: 16),

            // My Profile + Shareable Friend Code + Current Aura Frame
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.paper.withOpacity(0.92),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                  color: (myAura?.glowColor ?? AppColors.teal).withOpacity(0.28),
                  width: 1.3,
                ),
              ),
              child: Row(
                children: [
                  UserAvatar(
                    avatarDataUrl: app.avatarDataUrl.isNotEmpty
                        ? app.avatarDataUrl
                        : (app.myFriendProfile?.avatar ?? ''),
                    fallbackName: myName,
                    size: 58,
                    energyScore: myScore,
                    showAuraFrame: app.showAuraFrame,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          myName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.serif(
                              size: 18,
                              weight: FontWeight.w600,
                              color: AppColors.text),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          myScore != null && myScore > 0
                              ? (vi
                                  ? 'Điểm năng lượng của bạn: $myScore'
                                  : 'Your energy score: $myScore')
                              : (vi
                                  ? 'Đạt từ 200 điểm trở lên để mở khóa Khung Aura'
                                  : 'Reach 200+ score to unlock your Aura Frame'),
                          style: AppText.sans(
                            size: 12.2,
                            color: myAura?.glowColor ?? AppColors.muted,
                            weight: myAura != null
                                ? FontWeight.w600
                                : FontWeight.w400,
                          ),
                        ),
                        if (app.isAuthenticated) ...[
                          const SizedBox(height: 6),
                          GestureDetector(
                            onTap: () async {
                              await Clipboard.setData(
                                  ClipboardData(text: myCode));
                              if (!context.mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    vi
                                        ? 'Đã sao chép mã bạn bè: $myCode'
                                        : 'Copied friend code: $myCode',
                                  ),
                                ),
                              );
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: AppColors.teal.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                    color: AppColors.teal.withOpacity(0.28)),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.qr_code_2_rounded,
                                      size: 13.5, color: AppColors.teal),
                                  const SizedBox(width: 5),
                                  Text(
                                    'ID: $myCode',
                                    style: AppText.sans(
                                      size: 11.5,
                                      weight: FontWeight.w700,
                                      color: AppColors.teal,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.copy_rounded,
                                      size: 12, color: AppColors.teal),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Aura Frame Tier Showcase
            _auraTierShowcase(vi, app.avatarDataUrl),
            const SizedBox(height: 16),

            if (!app.isAuthenticated)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.paper.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(22),
                  border:
                      Border.all(color: AppColors.lavender.withOpacity(0.26)),
                ),
                child: Column(
                  children: [
                    Container(
                      width: 52,
                      height: 52,
                      decoration: BoxDecoration(
                        color: AppColors.lavender.withOpacity(0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.group_add_rounded,
                          size: 26, color: AppColors.lavender),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      vi
                          ? 'Đăng nhập để kết bạn & xem bảng điểm'
                          : 'Sign in to add friends & view scores',
                      textAlign: TextAlign.center,
                      style: AppText.serif(size: 19, color: AppColors.text),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      vi
                          ? 'Bạn đang dùng chế độ Khách. Hãy đăng nhập hoặc tạo tài khoản để tìm bạn qua tên, email hoặc mã EU-..., gửi lời mời kết bạn và xem điểm năng lượng của nhau.'
                          : 'You are in Guest mode. Sign in or create an account to find friends by name, email, or EU-... code and compare energy scores.',
                      textAlign: TextAlign.center,
                      style: AppText.sans(
                        size: 13,
                        color: AppColors.textSoft,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.lavender,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                          padding: const EdgeInsets.symmetric(vertical: 13),
                        ),
                        onPressed: () => context.read<AppState>().logout(),
                        icon: const Icon(Icons.login_rounded, size: 18),
                        label: Text(
                          vi
                              ? 'Đăng nhập / Tạo tài khoản'
                              : 'Sign in / Create account',
                          style: AppText.sans(
                            size: 13.8,
                            weight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else ...[
              // Find / Add friend card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.paper.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.teal.withOpacity(0.22)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      vi ? 'Tìm & Kết bạn bằng ID / Email' : 'Add by Friend ID or Email',
                      style: AppText.serif(size: 18, color: AppColors.text),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      vi
                          ? 'Nhập ID bạn bè (VD: EU-A1B2C3), Email đã đăng ký hoặc Tên để tìm và gửi lời mời ngay.'
                          : 'Enter a Friend ID (e.g. EU-A1B2C3), registered Email, or Name.',
                      style: AppText.sans(size: 11.8, color: AppColors.muted),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: _searchCtrl,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _runSearch(),
                      decoration: InputDecoration(
                        hintText: vi
                            ? 'Nhập ID (EU-...), Email hoặc Tên'
                            : 'Friend ID (EU-...), Email, or Name',
                        hintStyle: AppText.sans(
                            size: 12.8, color: AppColors.muted2),
                        filled: true,
                        fillColor: AppColors.canvas,
                        prefixIcon: const Icon(Icons.search_rounded,
                            size: 19, color: AppColors.teal),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                              color: AppColors.teal.withOpacity(0.2)),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide(
                              color: AppColors.teal.withOpacity(0.2)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppColors.teal,
                              side: BorderSide(
                                  color: AppColors.teal.withOpacity(0.4)),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 11),
                            ),
                            onPressed: _searching ? null : _runSearch,
                            icon: _searching
                                ? const SizedBox(
                                    width: 15,
                                    height: 15,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.teal,
                                    ),
                                  )
                                : const Icon(Icons.search_rounded, size: 17),
                            label: Text(
                              vi ? 'Tìm' : 'Search',
                              style: AppText.sans(
                                size: 13,
                                weight: FontWeight.w600,
                                color: AppColors.teal,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.lavender,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 11),
                            ),
                            onPressed: _busyId != null
                                ? null
                                : () => _sendRequest(
                                      identifier: _searchCtrl.text.trim(),
                                    ),
                            icon: const Icon(Icons.person_add_alt_1_rounded,
                                size: 17),
                            label: Text(
                              vi ? 'Kết bạn ngay' : 'Add by ID / Email',
                              style: AppText.sans(
                                size: 13,
                                weight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_searchError != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _searchError!,
                        style: AppText.sans(size: 12, color: AppColors.pink),
                      ),
                    ],
                    if (_hasSearched && !_searching && _searchResults.isEmpty) ...[
                      const SizedBox(height: 10),
                      Text(
                        vi
                            ? 'Không tìm thấy người dùng phù hợp.'
                            : 'No matching users found.',
                        style: AppText.sans(size: 12.5, color: AppColors.muted),
                      ),
                    ],
                    if (_searchResults.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ..._searchResults.map((cand) {
                        final score = cand.displayScore;
                        final busy = _busyId == cand.id;
                        return Container(
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.canvas.withOpacity(0.85),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                                color: AppColors.lavender.withOpacity(0.18)),
                          ),
                          child: Row(
                            children: [
                              UserAvatar(
                                avatarDataUrl: cand.avatar,
                                fallbackName: cand.name,
                                size: 42,
                                energyScore: score,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cand.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.sans(
                                        size: 13.5,
                                        weight: FontWeight.w700,
                                        color: AppColors.text,
                                      ),
                                    ),
                                    Text(
                                      score != null && score > 0
                                          ? '${cand.friendCode} · ${vi ? 'Điểm' : 'Score'} $score'
                                          : cand.friendCode,
                                      style: AppText.sans(
                                          size: 11.5, color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              if (cand.relationship == 'accepted')
                                Chip(
                                  label: Text(
                                    vi ? 'Bạn bè' : 'Friends',
                                    style: AppText.sans(
                                      size: 11,
                                      weight: FontWeight.w600,
                                      color: AppColors.teal,
                                    ),
                                  ),
                                  backgroundColor:
                                      AppColors.teal.withOpacity(0.12),
                                  side: BorderSide.none,
                                )
                              else if (cand.relationship == 'pending_sent')
                                Chip(
                                  label: Text(
                                    vi ? 'Đã gửi' : 'Sent',
                                    style: AppText.sans(
                                      size: 11,
                                      weight: FontWeight.w600,
                                      color: AppColors.gold,
                                    ),
                                  ),
                                  backgroundColor:
                                      AppColors.gold.withOpacity(0.14),
                                  side: BorderSide.none,
                                )
                              else
                                FilledButton(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppColors.lavender,
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10)),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 8),
                                  ),
                                  onPressed: busy
                                      ? null
                                      : () => _sendRequest(
                                            targetUserId: cand.id,
                                          ),
                                  child: Text(
                                    cand.relationship == 'pending_received'
                                        ? (vi ? 'Chấp nhận' : 'Accept')
                                        : (vi ? 'Kết bạn' : 'Add'),
                                    style: AppText.sans(
                                      size: 12,
                                      weight: FontWeight.w600,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        );
                      }),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Incoming friend requests
              if (app.incomingFriendRequests.isNotEmpty) ...[
                _sectionLabel(
                  vi
                      ? 'Lời mời kết bạn (${app.incomingFriendRequests.length})'
                      : 'Friend Requests (${app.incomingFriendRequests.length})',
                  AppColors.gold,
                ),
                const SizedBox(height: 8),
                ...app.incomingFriendRequests.map((req) {
                  final fid = req.friendshipId ?? '';
                  final busy = _busyId == fid;
                  final score = req.displayScore;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.paper.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.gold.withOpacity(0.3)),
                    ),
                    child: Row(
                      children: [
                        UserAvatar(
                          avatarDataUrl: req.avatar,
                          fallbackName: req.name,
                          size: 46,
                          energyScore: score,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                req.name,
                                style: AppText.sans(
                                  size: 14,
                                  weight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                              ),
                              Text(
                                score != null && score > 0
                                    ? '${req.friendCode} · ${vi ? 'Điểm' : 'Score'}: $score'
                                    : req.friendCode,
                                style: AppText.sans(
                                    size: 11.5, color: AppColors.muted),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: vi ? 'Từ chối' : 'Decline',
                          onPressed:
                              busy || fid.isEmpty ? null : () => _respond(fid, false),
                          icon: const Icon(Icons.close_rounded,
                              color: AppColors.pink),
                        ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.teal,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 8),
                          ),
                          onPressed:
                              busy || fid.isEmpty ? null : () => _respond(fid, true),
                          child: Text(
                            vi ? 'Chấp nhận' : 'Accept',
                            style: AppText.sans(
                              size: 12,
                              weight: FontWeight.w600,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 10),
              ],

              // Outgoing requests
              if (app.outgoingFriendRequests.isNotEmpty) ...[
                _sectionLabel(
                  vi
                      ? 'Lời mời đã gửi (${app.outgoingFriendRequests.length})'
                      : 'Sent Requests (${app.outgoingFriendRequests.length})',
                  AppColors.muted,
                ),
                const SizedBox(height: 8),
                ...app.outgoingFriendRequests.map((req) {
                  final fid = req.friendshipId ?? '';
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.paper.withOpacity(0.85),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        UserAvatar(
                          avatarDataUrl: req.avatar,
                          fallbackName: req.name,
                          size: 38,
                          energyScore: req.displayScore,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            '${req.name} (${req.friendCode})',
                            style: AppText.sans(
                              size: 13,
                              weight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: fid.isEmpty
                              ? null
                              : () => _respond(fid, false),
                          child: Text(
                            vi ? 'Hủy' : 'Cancel',
                            style: AppText.sans(
                                size: 12,
                                weight: FontWeight.w600,
                                color: AppColors.pink),
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 10),
              ],

              // Auto low-energy comfort toggle & notice
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.paper.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.pink.withOpacity(0.24)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.volunteer_activism_rounded,
                            size: 18, color: AppColors.pink),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            vi
                                ? 'Tự động gửi 1–2 câu an ủi, yêu đời khi bạn có năng lượng thấp (< 200)'
                                : 'Auto-send comforting words when a friend has low energy (< 200)',
                            style: AppText.sans(
                              size: 12.2,
                              weight: FontWeight.w600,
                              color: AppColors.text,
                            ),
                          ),
                        ),
                        Switch.adaptive(
                          value: app.autoEncourageLowFriends,
                          activeColor: AppColors.teal,
                          onChanged: (v) =>
                              app.setAutoEncourageLowFriends(v),
                        ),
                      ],
                    ),
                    if (app.lastAutoEncouragedNames.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        vi
                            ? '✓ Đã tự động gửi lời an ủi yêu đời tới: ${app.lastAutoEncouragedNames.join(', ')}'
                            : '✓ Auto-sent comfort message to: ${app.lastAutoEncouragedNames.join(', ')}',
                        style: AppText.sans(
                          size: 11.5,
                          weight: FontWeight.w600,
                          color: AppColors.teal,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 14),

              // Shared Energy Pet (220+ Honest Evaluation)
              if (app.friends.isNotEmpty) ...[
                if (app.friends.length > 1) ...[
                  SizedBox(
                    height: 40,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: app.friends.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final f = app.friends[idx];
                        final selected =
                            idx == (_selectedPetFriendIdx.clamp(0, app.friends.length - 1));
                        return ChoiceChip(
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedPetFriendIdx = idx),
                          avatar: UserAvatar(
                            avatarDataUrl: f.avatar,
                            fallbackName: f.name,
                            size: 22,
                            showAuraFrame: false,
                          ),
                          label: Text(
                            vi ? 'Pet cùng ${f.name}' : 'Pet w/ ${f.name}',
                            style: AppText.sans(
                              size: 11.5,
                              weight: FontWeight.w600,
                              color: selected ? Colors.white : AppColors.text,
                            ),
                          ),
                          selectedColor: AppColors.teal,
                          backgroundColor: AppColors.paper,
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
                Builder(builder: (_) {
                  final safeIdx =
                      _selectedPetFriendIdx.clamp(0, app.friends.length - 1);
                  final petFriend = app.friends[safeIdx];
                  return SharedEnergyPetCard(
                    friend: petFriend,
                    myAvatar: app.avatarDataUrl.isNotEmpty
                        ? app.avatarDataUrl
                        : (app.myFriendProfile?.avatar ?? ''),
                    myName: myName,
                    myScore: myScore,
                    vi: vi,
                    busy: _petBusy,
                    onNurture: () => _nurturePet(petFriend),
                    onRename: () => _renamePetDialog(petFriend, vi),
                    onComfortFriend: () =>
                        _sendEncouragement(petFriend, 'comfort'),
                    onAddMembers: () => _showInvitePetMembersModal(
                      seedFriend: petFriend,
                      existingGroup: null,
                      vi: vi,
                    ),
                  );
                }),
                if (app.petGroups.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ...app.petGroups.map(
                    (g) => GroupEnergyPetCard(
                      group: g,
                      vi: vi,
                      busy: _petBusy,
                      onNurture: () => _nurturePetGroup(g),
                      onRename: () => _renamePetGroupDialog(g, vi),
                      onAddMembers: () => _showInvitePetMembersModal(
                        seedFriend: null,
                        existingGroup: g,
                        vi: vi,
                      ),
                      onRemoveMember: (uid) async {
                        setState(() => _petBusy = true);
                        try {
                          await context.read<AppState>().removeMemberFromPetGroup(
                                groupId: g.id,
                                memberId: uid,
                              );
                        } on ApiException catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(e.message)));
                        } finally {
                          if (mounted) setState(() => _petBusy = false);
                        }
                      },
                    ),
                  ),
                ],
                const SizedBox(height: 14),
              ],

              // Recent Cheer & Comfort Feed
              if (app.friendEncouragements.isNotEmpty) ...[
                _sectionLabel(
                  vi
                      ? 'Lời Cổ vũ & An ủi (${app.friendEncouragements.length})'
                      : 'Cheers & Comforts (${app.friendEncouragements.length})',
                  AppColors.pink,
                ),
                const SizedBox(height: 8),
                ...app.friendEncouragements.take(5).map((item) {
                  final isComfort = item.kind == 'comfort';
                  final badgeColor = isComfort ? AppColors.pink : AppColors.teal;
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.paper.withOpacity(0.95),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: badgeColor.withOpacity(0.28)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        UserAvatar(
                          avatarDataUrl: item.senderAvatar,
                          fallbackName: item.senderName,
                          size: 38,
                          showAuraFrame: false,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.isMine
                                          ? (vi
                                              ? 'Bạn → ${item.recipientName}'
                                              : 'You → ${item.recipientName}')
                                          : (vi
                                              ? '${item.senderName} gửi bạn'
                                              : '${item.senderName} → You'),
                                      style: AppText.sans(
                                        size: 12.2,
                                        weight: FontWeight.w700,
                                        color: AppColors.text,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: badgeColor.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      item.isAuto
                                          ? (vi ? 'Tự động an ủi' : 'Auto comfort')
                                          : (isComfort
                                              ? (vi ? 'An ủi' : 'Comfort')
                                              : (vi ? 'Cổ vũ' : 'Cheer')),
                                      style: AppText.sans(
                                        size: 10,
                                        weight: FontWeight.w700,
                                        color: badgeColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                item.message,
                                style: AppText.sans(
                                  size: 12.6,
                                  color: AppColors.textSoft,
                                  height: 1.42,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                const SizedBox(height: 12),
              ],

              // Friends Leaderboard
              _sectionLabel(
                vi
                    ? 'Bạn bè & Bảng điểm (${app.friends.length})'
                    : 'Friends & Energy Board (${app.friends.length})',
                AppColors.teal,
              ),
              const SizedBox(height: 8),
              if (app.friendsError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    app.friendsError!,
                    style: AppText.sans(size: 12.5, color: AppColors.pink),
                  ),
                ),
              if (app.friends.isEmpty)
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppColors.paper.withOpacity(0.88),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    vi
                        ? 'Chưa có bạn bè nào. Hãy tìm bạn ở ô phía trên hoặc gửi mã $myCode cho bạn bè nhé!'
                        : 'No friends yet. Search above or share your code $myCode to connect!',
                    textAlign: TextAlign.center,
                    style: AppText.sans(
                      size: 13.5,
                      color: AppColors.muted,
                      height: 1.5,
                    ),
                  ),
                )
              else
                ...List.generate(app.friends.length, (index) {
                  final friend = app.friends[index];
                  final score = friend.displayScore;
                  final aura = AuraFrameSpec.forScore(score);
                  final level = score != null && score > 0
                      ? getLevelForScore(score)
                      : null;

                  return HaloProfileHoverCard(
                    name: friend.name,
                    avatarDataUrl: friend.avatar,
                    friendCode: friend.friendCode,
                    energyScore: score,
                    bestScore: friend.bestScore,
                    streak: friend.streak,
                    totalCheckIns: friend.totalCheckIns,
                    scoreHidden: friend.scoreHidden,
                    onCheer: () => _sendEncouragement(friend, 'cheer'),
                    onComfort: () => _sendEncouragement(friend, 'comfort'),
                    child: GestureDetector(
                      onTap: () => _showFriendDetailSheet(friend, vi, s),
                      child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.94),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: aura != null
                              ? aura.glowColor.withOpacity(0.45)
                              : (friend.isLowEnergy
                                  ? AppColors.pink.withOpacity(0.35)
                                  : AppColors.lavender.withOpacity(0.16)),
                          width: aura != null ? 1.5 : 1.0,
                        ),
                        boxShadow: aura != null
                            ? [
                                BoxShadow(
                                  color: aura.glowColor.withOpacity(
                                      aura.hasSunbeams ? 0.22 : 0.12),
                                  blurRadius: aura.hasSunbeams ? 18 : 14,
                                  offset: const Offset(0, 4),
                                ),
                              ]
                            : null,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              SizedBox(
                                width: 24,
                                child: Text(
                                  '#${index + 1}',
                                  textAlign: TextAlign.center,
                                  style: AppText.sans(
                                    size: 13,
                                    weight: FontWeight.w800,
                                    color: index == 0 && score != null && score >= 200
                                        ? AppColors.gold
                                        : AppColors.muted,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              UserAvatar(
                                avatarDataUrl: friend.avatar,
                                fallbackName: friend.name,
                                size: 52,
                                energyScore: score,
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      friend.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppText.serif(
                                        size: 16.5,
                                        weight: FontWeight.w600,
                                        color: AppColors.text,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    if (aura != null)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: aura.glowColor.withOpacity(0.13),
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          vi ? aura.labelVi : aura.labelEn,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppText.sans(
                                            size: 10.5,
                                            weight: FontWeight.w700,
                                            color: aura.glowColor,
                                          ),
                                        ),
                                      )
                                    else
                                      Text(
                                        vi
                                            ? '${friend.totalCheckIns} lần ghi nhận · ${friend.streak} ngày'
                                            : '${friend.totalCheckIns} check-ins · ${friend.streak}d streak',
                                        style: AppText.sans(
                                            size: 11.5, color: AppColors.muted),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    score != null && score > 0 ? '$score' : '—',
                                    style: AppText.serif(
                                      size: 22,
                                      weight: FontWeight.w700,
                                      color: aura?.glowColor ?? AppColors.textSoft,
                                    ),
                                  ),
                                  if (level != null)
                                    Text(
                                      s.levelName(level.name),
                                      style: AppText.sans(
                                        size: 11,
                                        color: AppColors.muted,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppColors.teal,
                                    side: BorderSide(
                                        color: AppColors.teal.withOpacity(0.35)),
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 6),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: _busyId != null
                                      ? null
                                      : () => _sendEncouragement(friend, 'cheer'),
                                  icon: const Icon(Icons.celebration_rounded,
                                      size: 14, color: AppColors.teal),
                                  label: Text(
                                    vi ? 'Cổ vũ' : 'Cheer',
                                    style: AppText.sans(
                                      size: 11.8,
                                      weight: FontWeight.w700,
                                      color: AppColors.teal,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton.icon(
                                  style: FilledButton.styleFrom(
                                    backgroundColor: friend.isLowEnergy
                                        ? AppColors.pink
                                        : AppColors.pink.withOpacity(0.14),
                                    foregroundColor: friend.isLowEnergy
                                        ? Colors.white
                                        : AppColors.pink,
                                    elevation: 0,
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 6),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: _busyId != null
                                      ? null
                                      : () =>
                                          _sendEncouragement(friend, 'comfort'),
                                  icon: Icon(
                                    Icons.favorite_rounded,
                                    size: 14,
                                    color: friend.isLowEnergy
                                        ? Colors.white
                                        : AppColors.pink,
                                  ),
                                  label: Text(
                                    friend.isLowEnergy
                                        ? (vi ? 'An ủi (Thấp)' : 'Comfort')
                                        : (vi ? 'An ủi' : 'Comfort'),
                                    style: AppText.sans(
                                      size: 11.8,
                                      weight: FontWeight.w700,
                                      color: friend.isLowEnergy
                                          ? Colors.white
                                          : AppColors.pink,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
                }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text, Color color) => Padding(
        padding: const EdgeInsets.only(left: 2),
        child: Text(
          text.toUpperCase(),
          style: AppText.sans(
            size: 11,
            weight: FontWeight.w700,
            color: color,
            letterSpacing: 1.0,
          ),
        ),
      );

  Widget _auraTierShowcase(bool vi, String avatarUrl) {
    final tiers = const [200, 350, 500, 700, 1000];
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.84),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.lavender.withOpacity(0.18)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            vi ? 'KHUNG AURA ĐIỂM CAO' : 'HIGH-SCORE AURA FRAMES',
            style: AppText.sans(
              size: 10.8,
              weight: FontWeight.w700,
              color: AppColors.lavender,
              letterSpacing: 0.9,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceEvenly,
              spacing: 8,
              runSpacing: 12,
              children: tiers.map((score) {
                final aura = AuraFrameSpec.forScore(score)!;
                final isPinnacle = score >= 1000;
                return SizedBox(
                  width: isPinnacle ? 106 : 92,
                  child: Column(
                    children: [
                      Padding(
                        padding: EdgeInsets.all(isPinnacle ? 6 : 8),
                        child: UserAvatar(
                          avatarDataUrl: avatarUrl,
                          size: isPinnacle ? 42 : 38,
                          energyScore: score,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isPinnacle ? '1000' : '$score+',
                        style: AppText.sans(
                          size: isPinnacle ? 12.2 : 11.5,
                          weight: FontWeight.w800,
                          color: aura.glowColor,
                        ),
                      ),
                      Text(
                        isPinnacle
                            ? (vi ? 'Đỉnh cao riêng' : 'Supreme Halo')
                            : aura.hasSunbeams
                                ? (vi ? 'Tia mặt trời' : 'Sunbeams')
                                : (vi ? 'Tia sáng' : 'Light rays'),
                        textAlign: TextAlign.center,
                        style: AppText.sans(
                          size: 9.8,
                          weight: isPinnacle ? FontWeight.w700 : FontWeight.w500,
                          color: isPinnacle ? aura.glowColor : AppColors.muted,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }
}
