import 'package:flutter/material.dart';

import '../audio.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/exercises.dart';

enum _Phase { loading, intro, exercise, done }


/// Runs one lesson: new words first, then exercises one at a time. Each answer
/// is graded by the server; wrong ones go back to the end of the queue until
/// every exercise has been answered correctly.
class LessonScreen extends StatefulWidget {
  const LessonScreen({super.key, required this.state, required this.language, required this.lessonId});

  final AppState state;
  final String language;
  final String lessonId;

  @override
  State<LessonScreen> createState() => _LessonScreenState();
}

class _LessonScreenState extends State<LessonScreen> {
  _Phase _phase = _Phase.loading;
  LessonStart? _lesson;
  String? _loadError;
  final _queue = <Exercise>[];
  Exercise? _current;
  int _step = 0; // changes per exercise shown, so the input widget starts fresh
  int _solved = 0;
  String _response = '';
  AnswerResult? _feedback;
  LessonResult? _result;
  bool _busy = false;
  final _clock = Stopwatch(); // time spent on the exercises, shown at the end

  @override
  void initState() {
    super.initState();
    widget.state.speaker.preloadEffects();
    _start();
  }

  @override
  void dispose() {
    widget.state.speaker.stop();
    super.dispose();
  }

  void _speak(String? clip) => widget.state.speaker.play(clip);

  Future<void> _start() async {
    setState(() => _loadError = null);
    try {
      final lesson = await widget.state.api.startLesson(widget.language, widget.lessonId);
      if (!mounted) return;
      setState(() {
        _lesson = lesson;
        _queue
          ..clear()
          ..addAll(lesson.exercises);
        _phase = _Phase.intro;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadError = '$e');
      await handleApiError(context, widget.state, e);
    }
  }

  void _begin() => setState(() {
        _clock.start();
        _phase = _Phase.exercise;
        _showNext();
      });

  void _showNext() {
    _current = _queue.removeAt(0);
    _response = '';
    _feedback = null;
    _step++;
    // Read a course-language prompt aloud as soon as it appears.
    _speak(_current!.promptAudio);
  }

  Future<void> _check() async {
    if (_busy || _feedback != null || _response.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final result = await widget.state.api.answer(_lesson!.attemptId, _current!.index, _response);
      if (!mounted) return;
      // Ding or buzz, then read the correct answer once that sound has
      // finished, unless the learner has already moved on.
      final step = _step;
      final clip = result.expectedAudio;
      widget.state.speaker.effect(result.correct ? SoundEffect.correct : SoundEffect.wrong).then((_) {
        if (mounted && step == _step && clip != null) _speak(clip);
      });
      setState(() {
        _feedback = result;
        if (result.correct) {
          _solved++;
        } else {
          _queue.add(_current!);
        }
      });
    } catch (e) {
      if (mounted) await handleApiError(context, widget.state, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _continue() async {
    if (_queue.isNotEmpty) {
      setState(_showNext);
      return;
    }
    setState(() => _busy = true);
    try {
      final result = await widget.state.api.complete(_lesson!.attemptId);
      _clock.stop();
      widget.state.applyLessonResult(result);
      if (mounted) {
        setState(() {
          _result = result;
          _feedback = null;
          _phase = _Phase.done;
        });
      }
    } catch (e) {
      if (mounted) await handleApiError(context, widget.state, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _quit() async {
    if (_phase == _Phase.exercise) {
      final quit = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Quit this lesson?'),
          content: const Text("You'll lose your progress in this lesson."),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Keep learning')),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Quit')),
          ],
        ),
      );
      if (quit != true) return;
    }
    if (mounted) Navigator.of(context).pop();
  }

  /// The lesson's new words, with their sounds, as a hint while answering.
  void _showHint() {
    final words = _lesson?.words ?? const <Word>[];
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) => SafeArea(
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.fromLTRB(20, 0, 20, 20), children: [
          const Text('Words in this lesson', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 12),
          for (final word in words) ...[_WordCard(word: word, onSpeak: _speak), const SizedBox(height: 10)],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = _lesson?.exercises.length ?? 1;
    return PopScope(
      canPop: _phase != _Phase.exercise,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _quit();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SkyBackground(
          skyHeight: _phase == _Phase.done ? 0.7 : 0.38,
          child: SafeArea(
            child: Column(children: [
              if (_phase != _Phase.done)
                PageWidth(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Row(children: [
                      HeaderButton(icon: Icons.close_rounded, tooltip: 'Leave lesson', onPressed: _quit),
                      const SizedBox(width: 12),
                      Expanded(child: _ProgressBar(value: _solved / total)),
                      const SizedBox(width: 12),
                      _Counter(solved: _solved, total: total),
                    ]),
                  ),
                ),
              Expanded(child: _body()),
              _bottomBar(),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _body() => switch (_phase) {
        _Phase.loading => _loadError != null
            ? LoadError(message: _loadError!, onRetry: _start)
            : const Center(child: CircularProgressIndicator()),
        _Phase.intro => _intro(),
        _Phase.exercise => _exercise(),
        _Phase.done => _done(),
      };

  Widget _intro() {
    final lesson = _lesson!;
    return ScrollPage(children: [
      const Text('New words', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
      const SizedBox(height: 2),
      Text('${lesson.title} · tap a word to hear it',
          style: const TextStyle(fontSize: 16, color: AppColors.muted, fontWeight: FontWeight.w600)),
      const SizedBox(height: 18),
      for (final word in lesson.words) ...[_WordCard(word: word, onSpeak: _speak), const SizedBox(height: 12)],
    ]);
  }

  Widget _exercise() {
    final ex = _current!;
    return ScrollPage(children: [
      Text(ex.instruction, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w900, height: 1.2)),
      const SizedBox(height: 16),
      _PromptCard(
        prompt: ex.prompt,
        onListen: ex.promptAudio == null ? null : () => _speak(ex.promptAudio),
        onHint: _lesson!.words.isEmpty ? null : _showHint,
      ),
      const SizedBox(height: 24),
      ExerciseInput(
        key: ValueKey(_step),
        exercise: ex,
        enabled: _feedback == null,
        onChanged: (value) => setState(() => _response = value),
        onSubmit: _check,
        onSpeak: _speak,
      ),
    ]);
  }

  Widget _done() {
    final result = _result!;
    final seconds = _clock.elapsed.inSeconds;
    final time = '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
    final perfect = result.accuracy >= 1;
    return ScrollPage(maxWidth: 520, centerVertically: true, children: [
      const Center(child: Mascot('🏆', size: 110, halo: Color(0xFFFFF1C9))),
      const SizedBox(height: 8),
      Text(perfect ? 'Perfect!' : 'You did it!',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, letterSpacing: -0.5)),
      const Text('Lesson complete!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 17, color: AppColors.muted, fontWeight: FontWeight.w700)),
      const SizedBox(height: 28),
      Wrap(alignment: WrapAlignment.center, spacing: 12, runSpacing: 12, children: [
        StatCard(icon: Icons.bolt_rounded, value: '+${result.xp}', label: 'XP earned', color: AppColors.gold),
        StatCard(
            icon: Icons.track_changes_rounded,
            value: '${(result.accuracy * 100).round()}%',
            label: perfect ? 'Amazing' : 'Accuracy',
            color: AppColors.sky),
        StatCard(icon: Icons.timer_rounded, value: time, label: 'Time', color: AppColors.green),
      ]),
      const SizedBox(height: 20),
      Center(
        child: Pill(
          icon: Icons.local_fire_department_rounded,
          label: '${result.streak} day streak',
          color: AppColors.orange,
          background: Colors.white,
        ),
      ),
    ]);
  }

  Widget _bottomBar() {
    final feedback = _feedback;
    if (_phase == _Phase.loading) return const SizedBox.shrink();
    if (feedback == null) {
      final (label, onPressed) = switch (_phase) {
        _Phase.intro => ('Start lesson', _begin),
        _Phase.done => ('Continue', () => Navigator.of(context).pop()),
        _ => ('Check', _response.trim().isEmpty || _busy ? null : _check),
      };
      return Container(
        color: _phase == _Phase.done ? Colors.transparent : Colors.white,
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: PageWidth(
          child: SizedBox(width: double.infinity, child: FilledButton(onPressed: onPressed, child: Text(label))),
        ),
      );
    }

    final good = feedback.correct;
    final title = good ? (feedback.typo ? 'Correct, but watch the spelling' : 'Correct!') : 'Not quite';
    final cheer = good ? const ['Nice!', 'Great job!', 'Well done!', 'Super!'][_step % 4] : 'Keep trying, you can do it!';
    final detail = (!good || feedback.typo) ? 'Correct answer: ${feedback.expected}' : null;
    final ink = good ? AppColors.greenDark : AppColors.redDark;
    return ClipPath(
      clipper: const CloudEdgeClipper(),
      child: Container(
        width: double.infinity,
        color: good ? AppColors.greenSoft : AppColors.redSoft,
        padding: const EdgeInsets.fromLTRB(20, 34, 20, 20),
        child: PageWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(good ? '🎉' : '💪🏾', textAlign: TextAlign.center, style: const TextStyle(fontSize: 40)),
            const SizedBox(height: 2),
            Text(title,
                textAlign: TextAlign.center, style: TextStyle(fontSize: 24, fontWeight: FontWeight.w900, color: ink)),
            Text(cheer,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: ink.withValues(alpha: 0.8))),
            if (detail != null || feedback.expectedAudio != null) ...[
              const SizedBox(height: 10),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (detail != null)
                  Flexible(
                    child: Text(detail,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: ink)),
                  ),
                if (feedback.expectedAudio != null) ...[
                  const SizedBox(width: 10),
                  SpeakerButton(onPressed: () => _speak(feedback.expectedAudio), size: 40),
                ],
              ]),
            ],
            const SizedBox(height: 16),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: good ? AppColors.green : AppColors.red),
              onPressed: _busy ? null : _continue,
              child: const Text('Continue'),
            ),
          ]),
        ),
      ),
    );
  }
}

class _ProgressBar extends StatelessWidget {
  const _ProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) => Container(
        height: 18,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.line),
        ),
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: value.clamp(0.0, 1.0)),
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: v == 0 ? 0.04 : v,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [AppColors.sky, Color(0xFF6DB8EC)]),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Counter extends StatelessWidget {
  const _Counter({required this.solved, required this.total});

  final int solved;
  final int total;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(8, 7, 12, 7),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(99),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.star_rounded, color: AppColors.gold, size: 20),
          const SizedBox(width: 3),
          Text('$solved/$total', style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
        ]),
      );
}

/// The exercise prompt on a white card, with listen and hint buttons
/// sitting on its bottom edge.
class _PromptCard extends StatelessWidget {
  const _PromptCard({required this.prompt, required this.onListen, required this.onHint});

  final String prompt;
  final VoidCallback? onListen;
  final VoidCallback? onHint;

  @override
  Widget build(BuildContext context) {
    final hasButtons = onListen != null || onHint != null;
    return Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
      Container(
        width: double.infinity,
        padding: EdgeInsets.only(bottom: hasButtons ? 36 : 0),
        child: SoftCard(
          padding: EdgeInsets.fromLTRB(20, 22, 20, hasButtons ? 48 : 26),
          child: Column(children: [
            Mascot(onListen != null ? '🦜' : '🧒🏾', size: 54),
            const SizedBox(height: 6),
            Text(prompt,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, height: 1.25)),
          ]),
        ),
      ),
      if (hasButtons)
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFFEDF1F5)),
            boxShadow: softShadow,
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (onListen != null) SpeakerButton(onPressed: onListen!, size: 52),
            if (onListen != null && onHint != null) const SizedBox(width: 12),
            if (onHint != null)
              SquareIconButton(icon: Icons.lightbulb_outline_rounded, tooltip: 'Hint', onPressed: onHint, size: 52),
          ]),
        ),
    ]);
  }
}

/// A new word with its meaning; tapping it plays the sound.
class _WordCard extends StatelessWidget {
  const _WordCard({required this.word, required this.onSpeak});

  final Word word;
  final ValueChanged<String?> onSpeak;

  @override
  Widget build(BuildContext context) => SoftCard(
        padding: const EdgeInsets.all(14),
        onTap: word.audio == null ? null : () => onSpeak(word.audio),
        child: Row(children: [
          if (word.audio != null) ...[
            SpeakerButton(onPressed: () => onSpeak(word.audio), size: 46),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(word.word, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
              const SizedBox(height: 2),
              Text(word.meaning,
                  style: const TextStyle(color: AppColors.muted, fontSize: 15, fontWeight: FontWeight.w600)),
            ]),
          ),
        ]),
      );
}
