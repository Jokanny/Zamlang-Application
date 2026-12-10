import 'package:flutter/material.dart';

import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'lesson_screen.dart';

/// The learning path: units of lessons that unlock one after another.
class CourseScreen extends StatefulWidget {
  const CourseScreen({super.key, required this.state, required this.language, required this.title});

  final AppState state;
  final String language;
  final String title;

  @override
  State<CourseScreen> createState() => _CourseScreenState();
}

class _CourseScreenState extends State<CourseScreen> {
  CourseDetail? _course;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final course = await widget.state.api.course(widget.language);
      if (mounted) {
        setState(() {
          _course = course;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
      await handleApiError(context, widget.state, e);
    }
  }

  Future<void> _open(LessonNode lesson) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => LessonScreen(state: widget.state, language: widget.language, lessonId: lesson.id),
    ));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final course = _course;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SkyBackground(
        skyHeight: 0.4,
        child: SafeArea(
          child: Column(children: [
            PageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Row(children: [
                  HeaderButton(
                      icon: Icons.arrow_back_rounded, tooltip: 'Back', onPressed: () => Navigator.of(context).maybePop()),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(widget.title,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 22)),
                  ),
                  StatsChips(state: widget.state),
                ]),
              ),
            ),
            Expanded(
              child: course == null
                  ? (_error != null
                      ? LoadError(message: _error!, onRetry: _load)
                      : const Center(child: CircularProgressIndicator()))
                  : ScrollPage(
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
                      children: [
                        if (course.draft)
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.goldSoft,
                              border: Border.all(color: AppColors.gold.withValues(alpha: 0.5)),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Row(children: [
                              Text('🚧', style: TextStyle(fontSize: 20)),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text('This course is a draft and is still being checked by native speakers.',
                                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                              ),
                            ]),
                          ),
                        for (final (u, unit) in course.units.indexed) ...[
                          const SizedBox(height: 18),
                          _UnitBanner(number: u + 1, title: unit.title, lessons: unit.lessons),
                          const SizedBox(height: 30),
                          for (final (i, lesson) in unit.lessons.indexed) ...[
                            Transform.translate(
                              // Zig-zag the path like a trail.
                              offset: Offset(const [0.0, 64.0, 0.0, -64.0][i % 4], 0),
                              child: _LessonBubble(
                                number: i + 1,
                                lesson: lesson,
                                current: lesson.unlocked && !lesson.done,
                                onTap: lesson.unlocked ? () => _open(lesson) : null,
                              ),
                            ),
                            const SizedBox(height: 24),
                          ],
                        ],
                      ],
                    ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _UnitBanner extends StatelessWidget {
  const _UnitBanner({required this.number, required this.title, required this.lessons});

  final int number;
  final String title;
  final List<LessonNode> lessons;

  @override
  Widget build(BuildContext context) {
    final done = lessons.where((l) => l.done).length;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 16, 18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppColors.sky, Color(0xFF6DB8EC)]),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [BoxShadow(color: AppColors.sky.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('UNIT $number',
                style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w900, letterSpacing: 1.2, fontSize: 13)),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 24)),
            const SizedBox(height: 4),
            Text('$done of ${lessons.length} lessons',
                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 14)),
          ]),
        ),
        Container(
          width: 64,
          height: 64,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.25), shape: BoxShape.circle),
          child: const Text('👋🏾', style: TextStyle(fontSize: 34)),
        ),
      ]),
    );
  }
}

class _LessonBubble extends StatelessWidget {
  const _LessonBubble({required this.number, required this.lesson, required this.current, required this.onTap});

  final int number;
  final LessonNode lesson;
  final bool current;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final (face, edge) = lesson.done
        ? (AppColors.gold, AppColors.goldDark)
        : lesson.unlocked
            ? (AppColors.green, AppColors.greenDark)
            : (const Color(0xFFE6EBF0), AppColors.lineDark);
    final bubble = Container(
      width: 80,
      height: 80,
      decoration: BoxDecoration(
        color: face,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: edge, offset: const Offset(0, 6))],
      ),
      alignment: Alignment.center,
      child: lesson.done
          ? const Icon(Icons.star_rounded, color: Colors.white, size: 44)
          : lesson.unlocked
              ? Text('$number', style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900))
              : const Icon(Icons.lock_rounded, color: Color(0xFFA3AEBB), size: 30),
    );
    return Semantics(
      button: onTap != null,
      label: '${lesson.title}, ${lesson.done ? 'done' : lesson.unlocked ? 'open' : 'locked'}',
      child: GestureDetector(
        onTap: onTap,
        child: Column(children: [
          if (current)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.line),
                boxShadow: softShadow,
              ),
              child: const Text('START',
                  style: TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w900, letterSpacing: 1)),
            ),
          // The next lesson gets a soft ring so it stands out.
          Container(
            padding: const EdgeInsets.all(7),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: current ? AppColors.green.withValues(alpha: 0.18) : Colors.transparent,
            ),
            child: bubble,
          ),
          const SizedBox(height: 6),
          Text(lesson.title,
              style: TextStyle(
                  fontWeight: FontWeight.w800, fontSize: 15, color: lesson.unlocked ? AppColors.ink : AppColors.muted)),
        ]),
      ),
    );
  }
}
