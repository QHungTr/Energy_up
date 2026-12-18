import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../i18n/strings.dart';
import '../models/check_in.dart';
import '../models/face_ai_result.dart';
import '../models/hawkins.dart';
import '../services/emotion_evaluator.dart';
import '../state/app_state.dart';
import '../theme/app_icons.dart';
import '../theme/app_theme.dart';
import '../widgets/aura_circle.dart';
import '../widgets/energy_slider.dart';
import '../widgets/face_ai_camera_dialog.dart';
import '../widgets/gradient_button.dart';
import '../widgets/paper_background.dart';

enum _Step { emotion, trigger, journal, practice }

/// The full multi-step check-in flow, pushed as a full-screen route.
class CheckInFlow extends StatefulWidget {
  final CheckIn? initialCheckIn;
  final String? initialTimeOfDay;

  const CheckInFlow({
    super.key,
    this.initialCheckIn,
    this.initialTimeOfDay,
  });

  @override
  State<CheckInFlow> createState() => _CheckInFlowState();
}

class _CheckInFlowState extends State<CheckInFlow> {
  _Step _step = _Step.emotion;

  Emotion? _emotion;
  List<String> _triggers = [];
  int _score = 200;
  String _reflection = '';
  String? _savedCheckInId;
  String? _timeOfDay;
  int _flowVersion = 0;

  @override
  void initState() {
    super.initState();
    final c = widget.initialCheckIn;
    if (c != null) {
      _emotion = emotions.firstWhere(
        (e) => e.label == c.emotion,
        orElse: () => Emotion(
          'custom_${c.id}',
          c.emotion,
          c.emotionEmoji.isNotEmpty ? c.emotionEmoji : '✨',
          c.score,
          c.score >= 200 ? 'high' : 'low',
        ),
      );
      _triggers = List<String>.from(c.triggers);
      _score = c.score;
      _reflection = c.reflection;
      _savedCheckInId = c.id;
      _timeOfDay = c.timeOfDay;
    } else if (widget.initialTimeOfDay != null &&
        timeOfDayOrder.contains(widget.initialTimeOfDay)) {
      _timeOfDay = widget.initialTimeOfDay!;
    } else {
      // Do not silently default to the current clock hour; require explicit
      // user selection of Morning / Afternoon / Evening / Night.
      _timeOfDay = null;
    }
  }

  void _onEmotion(Emotion e) {
    setState(() {
      final changedEmotion = _emotion?.id != e.id;
      _emotion = e;
      if (changedEmotion || widget.initialCheckIn == null) {
        _score = e.baseScore;
      }
      _step = _Step.trigger;
    });
  }

  void _onTriggers(List<String> labels) {
    setState(() {
      _triggers = labels;
      _step = _Step.journal;
    });
  }

  Future<void> _onJournal(int score, String reflection) async {
    final slot = _timeOfDay;
    if (slot == null) return;
    final app = context.read<AppState>();
    final now = DateTime.now();
    final existing = widget.initialCheckIn ??
        (_savedCheckInId != null
            ? app.checkIns.cast<CheckIn?>().firstWhere(
                  (item) => item?.id == _savedCheckInId,
                  orElse: () => null,
                )
            : null);

    final checkIn = CheckIn(
      id: existing?.id ?? 'checkin-${now.millisecondsSinceEpoch}',
      date: existing?.date ??
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}',
      time: existing?.time ??
          '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}',
      timeOfDay: slot,
      emotion: _emotion!.label,
      emotionEmoji: _emotion!.emoji,
      score: score,
      triggers: _triggers,
      reflection: reflection,
    );

    if (existing != null) {
      await app.updateCheckIn(checkIn);
    } else {
      await app.addCheckIn(checkIn);
    }
    if (!mounted) return;
    setState(() {
      _savedCheckInId = checkIn.id;
      _score = score;
      _reflection = reflection;
      _step = _Step.practice;
    });
  }

  void _resetToChooseAgain() {
    setState(() {
      _emotion = null;
      _triggers = [];
      _score = 200;
      _reflection = '';
      if (widget.initialCheckIn == null && widget.initialTimeOfDay == null) {
        _timeOfDay = null;
      }
      _flowVersion++;
      _step = _Step.emotion;
    });
  }

  Future<void> _discardCheckIn({bool repick = false}) async {
    final idToDelete = widget.initialCheckIn == null ? _savedCheckInId : null;
    if (idToDelete != null) {
      await context.read<AppState>().deleteCheckIn(idToDelete);
      if (!mounted) return;
      _savedCheckInId = null;
    }
    if (repick) {
      _resetToChooseAgain();
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.04, 0), end: Offset.zero)
                .animate(anim),
            child: child,
          ),
        ),
        child: switch (_step) {
          _Step.emotion => _EmotionStep(
              key: ValueKey('emotion_$_flowVersion'),
              initialEmotion: _emotion,
              selectedTimeOfDay: _timeOfDay,
              onTimeOfDayChanged: (val) => setState(() => _timeOfDay = val),
              onSelect: _onEmotion,
              onClose: () => _discardCheckIn(repick: false),
            ),
          _Step.trigger => _TriggerStep(
              key: ValueKey('trigger_$_flowVersion'),
              emotion: _emotion!,
              initialTriggers: _triggers,
              onSelect: _onTriggers,
              onBack: () => setState(() => _step = _Step.emotion),
              onReset: _resetToChooseAgain,
              onDiscard: () => _discardCheckIn(repick: false),
            ),
          _Step.journal => _JournalStep(
              key: ValueKey('journal_$_flowVersion'),
              emotion: _emotion!,
              triggers: _triggers,
              initialScore: _score,
              initialReflection: _reflection,
              selectedTimeOfDay: _timeOfDay,
              onTimeOfDayChanged: (val) => setState(() => _timeOfDay = val),
              onSubmit: _onJournal,
              onBack: () => setState(() => _step = _Step.trigger),
              onReset: _resetToChooseAgain,
              onDiscard: () => _discardCheckIn(repick: false),
            ),
          _Step.practice => _PracticeStep(
              key: ValueKey('practice_$_flowVersion'),
              score: _score,
              emotion: _emotion!,
              reflection: _reflection,
              isEditingExisting: widget.initialCheckIn != null,
              onRepick: () => _discardCheckIn(repick: true),
              onDiscardSaved: () async {
                final id = _savedCheckInId ?? widget.initialCheckIn?.id;
                if (id != null) {
                  await context.read<AppState>().deleteCheckIn(id);
                }
                if (mounted) Navigator.of(context).pop();
              },
              onDone: () => Navigator.of(context).pop(),
            ),
        },
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 1 — Emotion
// ---------------------------------------------------------------------------
class _EmotionStep extends StatefulWidget {
  final Emotion? initialEmotion;
  final String? selectedTimeOfDay;
  final ValueChanged<String> onTimeOfDayChanged;
  final ValueChanged<Emotion> onSelect;
  final VoidCallback onClose;
  const _EmotionStep({
    super.key,
    this.initialEmotion,
    this.selectedTimeOfDay,
    required this.onTimeOfDayChanged,
    required this.onSelect,
    required this.onClose,
  });

  @override
  State<_EmotionStep> createState() => _EmotionStepState();
}

class _EmotionStepState extends State<_EmotionStep> {
  String? _selected;
  Emotion? _customEmotion;
  CustomEmotionAssessment? _customAssessment;
  int? _customScoreOverride;
  FaceAiScanResult? _faceScanResult;
  final _customCtrl = TextEditingController();
  late List<Emotion> _shuffledLow;
  late List<Emotion> _shuffledHigh;

  @override
  void initState() {
    super.initState();
    final rng = Random();
    _shuffledLow = emotions.where((e) => e.group == 'low').toList()..shuffle(rng);
    _shuffledHigh = emotions.where((e) => e.group == 'high').toList()..shuffle(rng);
    final init = widget.initialEmotion;
    if (init != null) {
      final isPreset = emotions.any((e) => e.id == init.id);
      if (isPreset) {
        _selected = init.id;
      } else {
        _customCtrl.text = init.label;
        _customAssessment = CustomEmotionEvaluator.evaluate(init.label);
        _customScoreOverride = init.baseScore;
        _customEmotion = init;
      }
    }
  }

  @override
  void dispose() {
    _customCtrl.dispose();
    super.dispose();
  }

  void _evaluateCustomInput(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() {
        _customAssessment = null;
        _customEmotion = null;
        _customScoreOverride = null;
      });
      return;
    }
    final assessed = CustomEmotionEvaluator.evaluate(trimmed);
    setState(() {
      _selected = null;
      _faceScanResult = null;
      _customAssessment = assessed;
      _customScoreOverride = assessed.score;
      _customEmotion = assessed.toEmotion();
    });
  }

  static String _emojiForScore(int score, String fallback) {
    if (score <= 50) return '😩';
    if (score <= 75) return '😢';
    if (score <= 125) return '😰';
    if (score < 200) return '😤';
    if (score < 250) return '🌱';
    if (score < 350) return '😌';
    if (score < 500) return '🌸';
    if (score < 600) return '☀️';
    if (score < 1000) return '🕊';
    return fallback.isNotEmpty ? fallback : '👑';
  }

  void _adjustCustomScore(int newScore) {
    final assessed = _customAssessment;
    if (assessed == null) return;
    final snapped = snapToScale(newScore.clamp(20, 1000));
    final adjustedEmoji = snapped == assessed.score
        ? assessed.emoji
        : _emojiForScore(snapped, assessed.emoji);
    setState(() {
      _selected = null;
      _customScoreOverride = snapped;
      _customEmotion = Emotion(
        'custom_${assessed.customLabel.hashCode.abs()}',
        assessed.customLabel,
        adjustedEmoji,
        snapped,
        snapped >= 200 ? 'high' : 'low',
      );
    });
  }

  Future<void> _openFaceAiBeta(bool vi, Strings s) async {
    final res = await showFaceAiRecognitionDialog(context, vi: vi, s: s);
    if (res == null || !mounted) return;
    final emo = res.toEmotion(vi: vi);
    setState(() {
      _faceScanResult = res;
      _selected = null;
      _customAssessment = null;
      _customScoreOverride = null;
      _customCtrl.clear();
      _customEmotion = emo;
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = app.lang == Lang.vi;
    final low = _shuffledLow;
    final high = _shuffledHigh;
    Emotion? selectedEmotion = _customEmotion;
    if (selectedEmotion == null && _selected != null) {
      for (final e in emotions) {
        if (e.id == _selected) {
          selectedEmotion = e;
          break;
        }
      }
    }

    return PaperBackground(
      tint: const Color(0xFFFBE8DB),
      blob: AppColors.pinkLight,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          s.emotionStep.toString().toUpperCase(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.sans(
                              size: 11, weight: FontWeight.w700, color: AppColors.pink, letterSpacing: 1.6),
                        ),
                      ),
                      const SizedBox(width: 8),
                      GestureDetector(
                        onTap: widget.onClose,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.pinkLight.withOpacity(0.24),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.close,
                                  size: 14, color: AppColors.pink),
                              const SizedBox(width: 4),
                              Text(
                                vi ? 'Bỏ ghi nhận' : 'Discard',
                                style: AppText.sans(
                                  size: 11.5,
                                  weight: FontWeight.w600,
                                  color: AppColors.pink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(s.emotionTitle,
                      style: AppText.serif(size: 26, color: AppColors.text)),
                  const SizedBox(height: 4),
                  Text(s.emotionBody,
                      style:
                          AppText.sans(size: 14, color: AppColors.muted, height: 1.6)),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _MomentSelectorCard(
                      selectedTimeOfDay: widget.selectedTimeOfDay,
                      existingSlots: app.todayCheckIns
                          .map((item) => item.timeOfDay)
                          .toSet(),
                      vi: vi,
                      s: s,
                      onChanged: widget.onTimeOfDayChanged,
                    ),
                    const SizedBox(height: 16),
                    _buildFaceAiBetaCard(vi, s),
                    const SizedBox(height: 14),
                    _buildCustomEmotionCard(vi, s),
                    const SizedBox(height: 18),
                    _groupLabel(AppColors.pink, s.emotionBelowLabel),
                    const SizedBox(height: 12),
                    _grid(low, s, AppColors.pinkLight, const Color(0xFFFBE8DB)),
                    const SizedBox(height: 24),
                    _groupLabel(const Color(0xFF70A898), s.emotionAboveLabel),
                    const SizedBox(height: 12),
                    _grid(high, s, AppColors.tealSoft, const Color(0xFFEAEFD8)),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: GradientButton(
                enabled: selectedEmotion != null &&
                    widget.selectedTimeOfDay != null,
                colors: selectedEmotion != null &&
                        widget.selectedTimeOfDay != null
                    ? const [Color(0xFFC57E63), Color(0xFFD89478)]
                    : const [Color(0xFFF4E8D7), Color(0xFFF4E8D7)],
                onTap: (selectedEmotion == null ||
                        widget.selectedTimeOfDay == null)
                    ? null
                    : () => widget.onSelect(selectedEmotion!),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        widget.selectedTimeOfDay == null
                            ? (selectedEmotion == null
                                ? (vi
                                    ? 'Chọn buổi & cảm xúc để tiếp tục'
                                    : 'Choose time & emotion to continue')
                                : (vi
                                    ? 'Chọn Sáng / Chiều / Tối / Trước khi ngủ'
                                    : 'Select Morning / Afternoon / Evening / Night'))
                            : (selectedEmotion != null
                                ? s.emotionContinueWith(
                                    s.emotionLabel(selectedEmotion.label))
                                : s.emotionSelectPrompt),
                        style: AppText.sans(
                            size: 15,
                            weight: FontWeight.w500,
                            color: selectedEmotion != null &&
                                    widget.selectedTimeOfDay != null
                                ? Colors.white
                                : AppColors.muted),
                      ),
                      if (selectedEmotion != null &&
                          widget.selectedTimeOfDay != null) ...[
                        const SizedBox(width: 8),
                        const Icon(Icons.chevron_right, size: 18),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _groupLabel(Color dot, String label) => Row(
        children: [
          Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.sans(size: 12, color: AppColors.muted)),
          ),
        ],
      );

  Widget _grid(List<Emotion> list, Strings s, Color activeColor, Color bg) {
    final screenW = MediaQuery.sizeOf(context).width;
    final cols = screenW >= 720 ? 4 : 3;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: list.length,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: cols,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: screenW < 400 ? 74 : 78,
      ),
      itemBuilder: (context, i) {
        final e = list[i];
        final selected = _selected == e.id;
        return GestureDetector(
          onTap: () => setState(() {
            _selected = e.id;
            _customEmotion = null;
            _faceScanResult = null;
          }),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            decoration: BoxDecoration(
              color: selected ? activeColor : bg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: selected ? activeColor : Colors.transparent, width: 1.5),
              boxShadow: selected
                  ? [BoxShadow(color: activeColor.withOpacity(0.25), blurRadius: 12)]
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(AppIcons.emotion(e.label),
                    size: 23,
                    color: selected ? AppColors.text : AppColors.muted),
                const SizedBox(height: 6),
                Text(
                  s.emotionLabel(e.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                    size: screenW < 390 ? 11.2 : 11.8,
                    weight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? AppColors.text : AppColors.muted,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildFaceAiBetaCard(bool vi, Strings s) {
    final scan = _faceScanResult;
    final active = scan != null && _customEmotion != null;
    final accent = active
        ? (scan.isHigh ? AppColors.teal : AppColors.pink)
        : AppColors.teal;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: active
              ? accent.withOpacity(0.65)
              : AppColors.teal.withOpacity(0.28),
          width: active ? 1.6 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withOpacity(active ? 0.14 : 0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.teal.withOpacity(0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.face_retouching_natural_rounded,
                  size: 19,
                  color: AppColors.teal,
                ),
              ),
              const SizedBox(width: 10),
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
                          vi
                              ? 'Xác nhận biểu cảm bằng Camera'
                              : 'Verify Expression via Camera',
                          style: AppText.sans(
                            size: 13.2,
                            weight: FontWeight.w700,
                            color: AppColors.text,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.pink.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                                color: AppColors.pink.withOpacity(0.4)),
                          ),
                          child: Text(
                            vi ? 'Beta · Đang thử nghiệm' : 'Beta · Experimental',
                            style: AppText.sans(
                              size: 9.8,
                              weight: FontWeight.w800,
                              color: AppColors.pink,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      vi
                          ? 'Hội đồng 8 AI quét 20 biểu cảm trong 5 giây — kiểm tra biểu cảm thật, độ mệt mí mắt & phát hiện đổi nét mặt.'
                          : '8-AI Ensemble scans 20 expressions over 5s checking genuine smiles, eye fatigue, and sudden shifts.',
                      style: AppText.sans(
                          size: 11.5, color: AppColors.muted, height: 1.35),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (active) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.11),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(scan.emoji, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          vi
                              ? '${scan.labelVi} · ${scan.isHigh ? 'Mức Cao' : 'Mức Thấp'} (${scan.score} · Chân thực ${scan.authenticityScore}%)'
                              : '${scan.labelEn} · ${scan.isHigh ? 'High' : 'Low'} (${scan.score} · Auth ${scan.authenticityScore}%)',
                          style: AppText.sans(
                            size: 12,
                            weight: FontWeight.w700,
                            color: accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if ((vi
                          ? scan.authenticityBadgeVi
                          : scan.authenticityBadgeEn)
                      .isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '${scan.hasAuthenticityWarning ? '⚠️ ' : '✓ '}${vi ? scan.authenticityBadgeVi : scan.authenticityBadgeEn}',
                      style: AppText.sans(
                        size: 11,
                        weight: FontWeight.w600,
                        color: scan.hasAuthenticityWarning
                            ? const Color(0xFFB45309)
                            : AppColors.textSoft,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.teal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () => _openFaceAiBeta(vi, s),
              icon: const Icon(Icons.camera_alt_rounded, size: 17),
              label: Text(
                active
                    ? (vi
                        ? 'Quét lại khuôn mặt · AI Face (Beta)'
                        : 'Rescan Face · AI Face (Beta)')
                    : (vi
                        ? 'Quét biểu cảm khuôn mặt · AI Face (Beta)'
                        : 'Scan Facial Expression · AI Face (Beta)'),
                style: AppText.sans(
                    size: 12.5, weight: FontWeight.w700, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomEmotionCard(bool vi, Strings s) {
    final assessed = _customAssessment;
    final activeScore = _customScoreOverride ?? assessed?.score;
    final isHigh = (activeScore ?? 200) >= 200;
    final accent = assessed == null
        ? AppColors.lavender
        : (isHigh ? AppColors.teal : AppColors.pink);
    final lvl = activeScore != null ? getLevelForScore(activeScore) : null;
    final quickScores = const [75, 100, 150, 200, 250, 350, 500, 540, 600, 700, 1000];

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: assessed != null
              ? accent.withOpacity(0.6)
              : AppColors.lavender.withOpacity(0.24),
          width: assessed != null ? 1.5 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.edit_note_rounded, size: 20, color: accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  vi
                      ? 'Hoặc tự ghi trạng thái của bạn'
                      : 'Or write your own emotional state',
                  style: AppText.sans(
                    size: 13.2,
                    weight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            vi
                ? 'Nhập cảm giác hiện tại — hệ thống sẽ tự đánh giá Mức Cao hay Mức Thấp theo thang điểm Hawkins (20–1000).'
                : 'Describe how you feel — we will evaluate it as High or Low on the Hawkins scale (20–1000).',
            style: AppText.sans(
                size: 11.5, color: AppColors.muted, height: 1.35),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _customCtrl,
                  maxLength: 60,
                  style: AppText.sans(size: 13.5, color: AppColors.text),
                  decoration: InputDecoration(
                    hintText: vi
                        ? 'VD: Hơi áp lực deadline nhưng vẫn cố gắng...'
                        : 'e.g. A bit stressed yet hopeful...',
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.canvas,
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                          color: AppColors.lavender.withOpacity(0.3)),
                    ),
                    suffixIcon: _customCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.close_rounded, size: 17),
                            onPressed: () {
                              _customCtrl.clear();
                              _evaluateCustomInput('');
                            },
                          )
                        : null,
                  ),
                  onChanged: _evaluateCustomInput,
                  onSubmitted: _evaluateCustomInput,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: accent.withOpacity(0.16),
                  foregroundColor: accent,
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                onPressed: () => _evaluateCustomInput(_customCtrl.text),
                child: Text(
                  vi ? 'Đánh giá' : 'Evaluate',
                  style: AppText.sans(
                      size: 12.2, weight: FontWeight.w700, color: accent),
                ),
              ),
            ],
          ),
          if (assessed != null && activeScore != null && lvl != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: accent.withOpacity(0.10),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: accent.withOpacity(0.32)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        activeScore == assessed.score
                            ? assessed.emoji
                            : _emojiForScore(activeScore, assessed.emoji),
                        style: const TextStyle(fontSize: 18),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          isHigh
                              ? (vi
                                  ? 'MỨC CAO · $activeScore'
                                  : 'HIGH · $activeScore')
                              : (vi
                                  ? 'MỨC THẤP · $activeScore'
                                  : 'LOW · $activeScore'),
                          style: AppText.sans(
                            size: 10.8,
                            weight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        s.levelName(lvl.name),
                        style: AppText.sans(
                          size: 12,
                          weight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    activeScore == assessed.score
                        ? (vi ? assessed.reasonVi : assessed.reasonEn)
                        : (isHigh
                            ? (vi
                                ? 'Đã tinh chỉnh sang MỨC CAO ($activeScore · ${s.levelName(lvl.name)}).'
                                : 'Adjusted to HIGH ($activeScore · ${s.levelName(lvl.name)}).')
                            : (vi
                                ? 'Đã tinh chỉnh sang MỨC THẤP ($activeScore · ${s.levelName(lvl.name)}).'
                                : 'Adjusted to LOW ($activeScore · ${s.levelName(lvl.name)}).')),
                    style: AppText.sans(
                      size: 11.8,
                      color: AppColors.textSoft,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    vi
                        ? 'Tinh chỉnh điểm trên thang có sẵn (nếu muốn):'
                        : 'Fine-tune on the scale (optional):',
                    style: AppText.sans(size: 10.8, color: AppColors.muted),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 5,
                    runSpacing: 5,
                    children: quickScores.map((sc) {
                      final picked = activeScore == sc;
                      final scColor =
                          sc >= 200 ? AppColors.teal : AppColors.pink;
                      return GestureDetector(
                        onTap: () => _adjustCustomScore(sc),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: picked
                                ? scColor
                                : AppColors.paper.withOpacity(0.9),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: picked
                                  ? scColor
                                  : scColor.withOpacity(0.32),
                            ),
                          ),
                          child: Text(
                            '$sc',
                            style: AppText.sans(
                              size: 10.8,
                              weight: FontWeight.w700,
                              color: picked ? Colors.white : scColor,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 2 — Trigger
// ---------------------------------------------------------------------------
class _TriggerStep extends StatefulWidget {
  final Emotion emotion;
  final List<String> initialTriggers;
  final ValueChanged<List<String>> onSelect;
  final VoidCallback onBack;
  final VoidCallback onReset;
  final VoidCallback onDiscard;
  const _TriggerStep({
    super.key,
    required this.emotion,
    this.initialTriggers = const [],
    required this.onSelect,
    required this.onBack,
    required this.onReset,
    required this.onDiscard,
  });

  @override
  State<_TriggerStep> createState() => _TriggerStepState();
}

class _TriggerStepState extends State<_TriggerStep> {
  final Set<String> _selected = {};

  @override
  void initState() {
    super.initState();
    for (final tr in triggers) {
      if (widget.initialTriggers.contains(tr.label)) {
        _selected.add(tr.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = app.lang == Lang.vi;
    final selectedLabels = triggers
        .where((tr) => _selected.contains(tr.id))
        .map((tr) => tr.label)
        .toList();

    return PaperBackground(
      tint: const Color(0xFFFEF0E6),
      blob: AppColors.goldLight,
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _StepTopBar(
                    backLabel: s.back,
                    accent: AppColors.gold,
                    vi: vi,
                    onBack: widget.onBack,
                    onReset: widget.onReset,
                    onDiscard: widget.onDiscard,
                  ),
                  const SizedBox(height: 12),
                  Text(s.triggerStep.toString().toUpperCase(),
                      style: AppText.sans(
                          size: 11, weight: FontWeight.w700, color: AppColors.gold, letterSpacing: 2)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(AppIcons.emotion(widget.emotion.label),
                          size: 24, color: AppColors.gold),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(s.triggerTitle,
                            style: AppText.serif(size: 26, color: AppColors.text)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(s.triggerBody(s.emotionLabel(widget.emotion.label)),
                      style: AppText.sans(size: 14, color: AppColors.muted, height: 1.6)),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: triggers.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount:
                        MediaQuery.sizeOf(context).width >= 720 ? 3 : 2,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    mainAxisExtent: 64,
                  ),
                  itemBuilder: (context, i) {
                    final tr = triggers[i];
                    final selected = _selected.contains(tr.id);
                    return GestureDetector(
                      onTap: () => setState(() {
                        selected ? _selected.remove(tr.id) : _selected.add(tr.id);
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFF5C4A0).withOpacity(0.32)
                              : AppColors.paper.withOpacity(0.86),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected
                                ? AppColors.gold
                                : AppColors.goldLight.withOpacity(0.25),
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(AppIcons.trigger(tr.label),
                                size: 20,
                                color: selected ? AppColors.gold : AppColors.muted),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                s.triggerLabel(tr.label),
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.sans(
                                  size: 13,
                                  weight:
                                      selected ? FontWeight.w600 : FontWeight.w500,
                                  color: selected
                                      ? AppColors.text
                                      : AppColors.textSoft,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: GradientButton(
                colors: _selected.isNotEmpty
                    ? const [Color(0xFFE0A070), Color(0xFFF5C4A0)]
                    : const [AppColors.lavender2, AppColors.lavender],
                onTap: () => widget.onSelect(selectedLabels),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      _selected.isNotEmpty
                          ? s.triggerContinueWith(_selected.length)
                          : s.triggerSkip,
                      style: AppText.sans(
                          size: 15, weight: FontWeight.w500, color: Colors.white),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 3 — Journal (score + reflection)
// ---------------------------------------------------------------------------
class _JournalStep extends StatefulWidget {
  final Emotion emotion;
  final List<String> triggers;
  final int initialScore;
  final String initialReflection;
  final String? selectedTimeOfDay;
  final ValueChanged<String> onTimeOfDayChanged;
  final Future<void> Function(int, String) onSubmit;
  final VoidCallback onBack;
  final VoidCallback onReset;
  final VoidCallback onDiscard;
  const _JournalStep({
    super.key,
    required this.emotion,
    required this.triggers,
    required this.initialScore,
    this.initialReflection = '',
    required this.selectedTimeOfDay,
    required this.onTimeOfDayChanged,
    required this.onSubmit,
    required this.onBack,
    required this.onReset,
    required this.onDiscard,
  });

  @override
  State<_JournalStep> createState() => _JournalStepState();
}

class _JournalStepState extends State<_JournalStep> {
  late int _score = widget.initialScore;
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialReflection);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = app.lang == Lang.vi;

    return PaperBackground(
      tint: const Color(0xFFFEF0E6),
      blob: AppColors.goldLight,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _StepTopBar(
                    backLabel: s.back,
                    accent: AppColors.gold,
                    vi: vi,
                    onBack: widget.onBack,
                    onReset: widget.onReset,
                    onDiscard: widget.onDiscard,
                  ),
                    const SizedBox(height: 12),
                    Text(s.journalStep.toString().toUpperCase(),
                        style: AppText.sans(
                            size: 11, weight: FontWeight.w700, color: AppColors.gold, letterSpacing: 2)),
                    const SizedBox(height: 4),
                    Text(s.journalTitle,
                        style: AppText.serif(size: 26, color: AppColors.text)),
                    const SizedBox(height: 4),
                    Text(s.journalBody,
                        style: AppText.sans(
                            size: 14, color: AppColors.muted, height: 1.6)),
                    const SizedBox(height: 12),
                    Text(
                      vi ? 'Khoảnh khắc trong ngày' : 'Time of day',
                      style: AppText.sans(
                        size: 12,
                        weight: FontWeight.w600,
                        color: AppColors.muted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 7,
                      runSpacing: 7,
                      children: timeOfDayOrder.map((slot) {
                        final selected = widget.selectedTimeOfDay == slot;
                        final label = slot == 'Night'
                            ? s.todayBeforeSleep
                            : s.tod(slot);
                        return GestureDetector(
                          onTap: () => widget.onTimeOfDayChanged(slot),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 6),
                            decoration: BoxDecoration(
                              color: selected
                                  ? AppColors.lavender
                                  : AppColors.paper.withOpacity(0.85),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                color: selected
                                    ? AppColors.lavender
                                    : AppColors.lavender.withOpacity(0.25),
                              ),
                            ),
                            child: Text(
                              label,
                              style: AppText.sans(
                                size: 11.8,
                                weight: FontWeight.w600,
                                color: selected
                                    ? Colors.white
                                    : AppColors.textSoft,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    // Score selector card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [
                          AuraCircle(score: _score, size: AuraSize.md),
                          const SizedBox(height: 16),
                          EnergySlider(
                            value: _score,
                            onChanged: (v) => setState(() => _score = v),
                          ),
                          const SizedBox(height: 16),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: Text(s.journalCommonLevels,
                                style: AppText.sans(
                                    size: 12, color: AppColors.muted)),
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: hawkinsLevels.map((l) {
                              final active = _score == l.score;
                              return GestureDetector(
                                onTap: () => setState(() => _score = l.score),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: active
                                        ? l.auraOuter.withOpacity(0.31)
                                        : const Color(0xFFDCCDB8).withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: active
                                            ? l.auraOuter
                                            : Colors.transparent),
                                  ),
                                  child: Text(
                                    '${l.score} · ${s.levelName(l.name)}',
                                    style: AppText.sans(
                                      size: 12,
                                      weight: active
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                      color: active
                                          ? AppColors.text
                                          : AppColors.muted,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ],
                      ),
                    ),
                    if (widget.triggers.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: widget.triggers
                            .map((tr) => Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF5C4A0).withOpacity(0.25),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                        color: const Color(0xFFF5C4A0)
                                            .withOpacity(0.4)),
                                  ),
                                  child: Text(s.triggerLabel(tr),
                                      style: AppText.sans(
                                          size: 12, color: AppColors.gold)),
                                ))
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Text(s.journalReflection,
                        style: AppText.sans(size: 13, color: AppColors.muted)),
                    if (context.watch<AppState>().journalPromptsEnabled) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: (s.lang == Lang.vi
                                ? const [
                                    'Điều gì vừa làm mình dao động?',
                                    'Cơ thể mình đang muốn nhắn gì?',
                                    'Điều nhỏ mình biết ơn lúc này...',
                                  ]
                                : const [
                                    'What shifted my energy just now?',
                                    'What is my body asking for?',
                                    'One small thing I feel grateful for...',
                                  ])
                            .map((prompt) => InkWell(
                                  onTap: () {
                                    final cur = _controller.text.trim();
                                    _controller.text =
                                        cur.isEmpty ? '$prompt ' : '$cur\n$prompt ';
                                    _controller.selection =
                                        TextSelection.fromPosition(
                                      TextPosition(
                                          offset: _controller.text.length),
                                    );
                                  },
                                  borderRadius: BorderRadius.circular(12),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: AppColors.teal.withOpacity(0.09),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                          color:
                                              AppColors.teal.withOpacity(0.25)),
                                    ),
                                    child: Text(
                                      prompt,
                                      style: AppText.sans(
                                          size: 11.5, color: AppColors.teal),
                                    ),
                                  ),
                                ))
                            .toList(),
                      ),
                    ],
                    const SizedBox(height: 8),
                    TextField(
                      controller: _controller,
                      maxLines: 5,
                      style: AppText.sans(size: 15, color: AppColors.text, height: 1.7),
                      decoration: InputDecoration(
                        hintText: s.journalPlaceholder,
                        hintStyle:
                            AppText.sans(size: 15, color: AppColors.muted2, height: 1.5),
                        filled: true,
                        fillColor: AppColors.paper.withOpacity(0.85),
                        contentPadding: const EdgeInsets.all(16),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(
                              color: AppColors.lavender.withOpacity(0.15), width: 1.5),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(
                              color: AppColors.lavender.withOpacity(0.15), width: 1.5),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: const BorderSide(
                              color: AppColors.lavender, width: 1.5),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: GradientButton(
                enabled: widget.selectedTimeOfDay != null,
                colors: widget.selectedTimeOfDay != null
                    ? const [Color(0xFFE0A070), Color(0xFFF5C4A0)]
                    : const [Color(0xFFF4E8D7), Color(0xFFF4E8D7)],
                onTap: widget.selectedTimeOfDay == null
                    ? null
                    : () => widget.onSubmit(_score, _controller.text),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(s.journalSave,
                        style: AppText.sans(
                            size: 15,
                            weight: FontWeight.w500,
                            color: widget.selectedTimeOfDay != null
                                ? Colors.white
                                : AppColors.muted)),
                    const SizedBox(width: 8),
                    const Icon(Icons.chevron_right, size: 18),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 4 — Suggested practice
// ---------------------------------------------------------------------------
class _PracticeStep extends StatelessWidget {
  final int score;
  final Emotion emotion;
  final String reflection;
  final bool isEditingExisting;
  final VoidCallback onRepick;
  final VoidCallback onDiscardSaved;
  final VoidCallback onDone;
  const _PracticeStep({
    super.key,
    required this.score,
    required this.emotion,
    required this.reflection,
    this.isEditingExisting = false,
    required this.onRepick,
    required this.onDiscardSaved,
    required this.onDone,
  });

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final s = app.s;
    final vi = app.lang == Lang.vi;
    final level = getLevelForScore(score);
    final isAbove = score >= 200;
    final levelName = s.levelName(level.name);
    final practiceName = s.levelPractice(level.practice);

    return PaperBackground(
      tint: Color.alphaBlend(level.auraOuter.withOpacity(0.18), AppColors.canvas),
      blob: level.auraOuter,
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  children: [
                    Text(s.practiceSaved.toString().toUpperCase(),
                        style: AppText.sans(
                            size: 11, color: AppColors.muted, letterSpacing: 1.2)),
                    const SizedBox(height: 12),
                    AuraCircle(score: score, size: AuraSize.md),
                    const SizedBox(height: 16),
                    // Summary
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.8),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(AppIcons.emotion(emotion.label),
                                  size: 20, color: AppColors.textSoft),
                              const SizedBox(width: 8),
                              Text(s.emotionLabel(emotion.label),
                                  style: AppText.sans(
                                      size: 15, weight: FontWeight.w600)),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 2),
                                decoration: BoxDecoration(
                                  color: isAbove
                                      ? const Color(0xFFEAEFD8)
                                      : const Color(0xFFF7ECDB),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text('$score',
                                    style: AppText.sans(
                                        size: 14,
                                        weight: FontWeight.w700,
                                        color: isAbove
                                            ? AppColors.aboveText
                                            : AppColors.belowText)),
                              ),
                            ],
                          ),
                          if (reflection.trim().isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              '"${reflection.length > 120 ? '${reflection.substring(0, 120)}…' : reflection}"',
                              style: AppText.sans(
                                  size: 14,
                                  color: AppColors.textSoft,
                                  height: 1.7,
                                  style: FontStyle.italic),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(s.practiceOffering,
                          style: AppText.sans(size: 13, color: AppColors.muted)),
                    ),
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            level.auraOuter.withOpacity(0.125),
                            level.auraInner.withOpacity(0.08),
                          ],
                        ),
                        borderRadius: BorderRadius.circular(24),
                        border:
                            Border.all(color: level.auraOuter.withOpacity(0.25), width: 1.5),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: level.auraOuter.withOpacity(0.21),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Center(
                                    child: Icon(Icons.spa_rounded,
                                        size: 20, color: level.auraInner)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(practiceName,
                                    style: AppText.serif(
                                        size: 18, color: AppColors.text, height: 1.3)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(s.levelPracticeDetail(level.name, level.practiceDetail),
                              style: AppText.sans(
                                  size: 15, color: AppColors.text, height: 1.8)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.paper.withOpacity(0.7),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                            color: AppColors.lavender.withOpacity(0.12)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(s.practiceReflectionLabel,
                              style: AppText.sans(
                                  size: 12,
                                  weight: FontWeight.w600,
                                  color: AppColors.lavender)),
                          const SizedBox(height: 4),
                          Text(
                            isAbove
                                ? s.practiceAbove(levelName, score)
                                : s.practiceBelow(levelName, score),
                            style: AppText.sans(
                                size: 14, color: AppColors.textSoft, height: 1.7),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GradientButton(
                    colors: const [AppColors.lavender, AppColors.lavenderLight],
                    onTap: onDone,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.check, size: 18),
                        const SizedBox(width: 8),
                        Text(s.practiceBackToToday,
                            style: AppText.sans(
                                size: 15, weight: FontWeight.w500, color: Colors.white)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 14,
                    runSpacing: 4,
                    children: [
                      TextButton.icon(
                        onPressed: onRepick,
                        icon: const Icon(Icons.refresh_rounded,
                            size: 16, color: AppColors.gold),
                        label: Text(
                          vi ? 'Chọn lại năng lượng' : 'Re-pick energy',
                          style: AppText.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: AppColors.gold),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: onDiscardSaved,
                        icon: const Icon(Icons.delete_outline_rounded,
                            size: 16, color: AppColors.pink),
                        label: Text(
                          vi
                              ? (isEditingExisting
                                  ? 'Xóa ghi nhận này'
                                  : 'Bỏ ghi nhận vừa lưu')
                              : (isEditingExisting
                                  ? 'Delete this check-in'
                                  : 'Discard check-in'),
                          style: AppText.sans(
                              size: 12.5,
                              weight: FontWeight.w600,
                              color: AppColors.pink),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepTopBar extends StatelessWidget {
  final String backLabel;
  final Color accent;
  final bool vi;
  final VoidCallback onBack;
  final VoidCallback onReset;
  final VoidCallback onDiscard;
  const _StepTopBar({
    required this.backLabel,
    required this.accent,
    required this.vi,
    required this.onBack,
    required this.onReset,
    required this.onDiscard,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        GestureDetector(
          onTap: onBack,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.chevron_left, size: 16, color: accent),
              const SizedBox(width: 2),
              Text(backLabel, style: AppText.sans(size: 13.5, color: accent)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            alignment: WrapAlignment.end,
            spacing: 6,
            runSpacing: 6,
            children: [
              GestureDetector(
                onTap: onReset,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: accent.withOpacity(0.14),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.refresh_rounded, size: 13, color: accent),
                      const SizedBox(width: 3),
                      Text(
                        vi ? 'Chọn lại' : 'Re-pick',
                        style: AppText.sans(
                          size: 11.2,
                          weight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              GestureDetector(
                onTap: onDiscard,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: AppColors.pinkLight.withOpacity(0.24),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.close_rounded, size: 13, color: AppColors.pink),
                      const SizedBox(width: 3),
                      Text(
                        vi ? 'Bỏ ghi nhận' : 'Discard',
                        style: AppText.sans(
                          size: 11.2,
                          weight: FontWeight.w600,
                          color: AppColors.pink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MomentSelectorCard extends StatelessWidget {
  final String? selectedTimeOfDay;
  final Set<String> existingSlots;
  final bool vi;
  final Strings s;
  final ValueChanged<String> onChanged;

  const _MomentSelectorCard({
    required this.selectedTimeOfDay,
    required this.existingSlots,
    required this.vi,
    required this.s,
    required this.onChanged,
  });

  static IconData _slotIcon(String slot) => switch (slot) {
        'Morning' => Icons.wb_twilight_rounded,
        'Afternoon' => Icons.wb_sunny_outlined,
        'Evening' => Icons.nights_stay_outlined,
        _ => Icons.auto_awesome_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final missing = selectedTimeOfDay == null;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.paper.withOpacity(0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: missing
              ? AppColors.pink.withOpacity(0.45)
              : AppColors.teal.withOpacity(0.35),
          width: 1.3,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                missing
                    ? Icons.schedule_rounded
                    : Icons.check_circle_outline_rounded,
                size: 16,
                color: missing ? AppColors.pink : AppColors.teal,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  vi
                      ? 'Chọn buổi ghi nhận hôm nay *'
                      : 'Choose time of day *',
                  style: AppText.sans(
                    size: 13,
                    weight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
              if (missing)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.pinkLight.withOpacity(0.28),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    vi ? 'Bắt buộc' : 'Required',
                    style: AppText.sans(
                      size: 10.5,
                      weight: FontWeight.w700,
                      color: AppColors.pink,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: timeOfDayOrder.map((slot) {
              final selected = selectedTimeOfDay == slot;
              final done = existingSlots.contains(slot);
              final label =
                  slot == 'Night' ? s.todayBeforeSleep : s.tod(slot);
              return GestureDetector(
                onTap: () => onChanged(slot),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: selected
                        ? AppColors.pink
                        : AppColors.canvas.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? AppColors.pink
                          : AppColors.pinkLight.withOpacity(0.45),
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _slotIcon(slot),
                        size: 15,
                        color: selected ? Colors.white : AppColors.textSoft,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: AppText.sans(
                          size: 12.5,
                          weight: FontWeight.w600,
                          color: selected ? Colors.white : AppColors.text,
                        ),
                      ),
                      if (done) ...[
                        const SizedBox(width: 5),
                        Icon(
                          Icons.check_rounded,
                          size: 13,
                          color: selected ? Colors.white70 : AppColors.teal,
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
