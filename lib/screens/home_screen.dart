import 'package:flutter/material.dart';

import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'course_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.state});

  final AppState state;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<CourseSummary>? _courses;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final courses = await widget.state.api.courses();
      if (mounted) {
        setState(() {
          _courses = courses;
          _error = null;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
      await handleApiError(context, widget.state, e);
    }
  }

  Future<void> _open(CourseSummary course) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => CourseScreen(state: widget.state, language: course.language, title: course.name),
    ));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final name = widget.state.user?.displayName ?? '';
    return Scaffold(
      backgroundColor: Colors.white,
      body: SkyBackground(
        skyHeight: 0.5,
        child: SafeArea(
          child: Column(children: [
            PageWidth(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                child: Row(children: [
                  const Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text('Zamlang',
                          style: TextStyle(
                              fontWeight: FontWeight.w900, color: AppColors.green, fontSize: 26, letterSpacing: -0.5)),
                    ),
                  ),
                  const Spacer(),
                  StatsChips(state: widget.state),
                  PopupMenuButton<String>(
                    tooltip: 'Account',
                    icon: const Icon(Icons.more_vert_rounded, color: AppColors.ink),
                    onSelected: (_) => widget.state.logout(),
                    itemBuilder: (_) => const [PopupMenuItem(value: 'logout', child: Text('Log out'))],
                  ),
                ]),
              ),
            ),
            Expanded(child: _body(name)),
          ]),
        ),
      ),
    );
  }

  void _comingSoon(CourseSummary course) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('${course.name} lessons are on the way. Check back soon!')));
  }

  Widget _body(String name) {
    if (_courses == null) {
      return _error != null ? LoadError(message: _error!, onRetry: _load) : const Center(child: CircularProgressIndicator());
    }
    final ready = [for (final c in _courses!) if (!c.comingSoon) c];
    final soon = [for (final c in _courses!) if (c.comingSoon) c];
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([_load(), widget.state.refresh()]);
      },
      child: ScrollPage(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Muli shani, $name!',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1.15, letterSpacing: -0.3)),
                const SizedBox(height: 6),
                const Text('Pick a language to keep learning.',
                    style: TextStyle(fontSize: 16, color: AppColors.muted, fontWeight: FontWeight.w600)),
              ]),
            ),
            const Mascot('🧒🏾', size: 62),
          ]),
          const SizedBox(height: 18),
          for (final (i, course) in ready.indexed) ...[
            _CourseCard(course: course, colorIndex: i, onTap: () => _open(course)),
            const SizedBox(height: 16),
          ],
          if (soon.isNotEmpty) ...[
            const SizedBox(height: 10),
            const Text('Coming soon', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
            const SizedBox(height: 2),
            const Text('More Zambian languages are on the way.',
                style: TextStyle(fontSize: 15, color: AppColors.muted, fontWeight: FontWeight.w600)),
            const SizedBox(height: 14),
            _SoonGrid(courses: soon, onTap: _comingSoon),
          ],
        ],
      ),
    );
  }
}

class _CourseCard extends StatelessWidget {
  const _CourseCard({required this.course, required this.colorIndex, required this.onTap});

  final CourseSummary course;
  final int colorIndex;
  final VoidCallback onTap;

  static const _badges = [
    (AppColors.sky, AppColors.skyDark),
    (AppColors.green, AppColors.greenDark),
    (AppColors.orange, Color(0xFFD9651B)),
  ];

  @override
  Widget build(BuildContext context) {
    final progress = course.lessonCount == 0 ? 0.0 : course.completedCount / course.lessonCount;
    final (color, edge) = _badges[colorIndex % _badges.length];
    final started = course.completedCount > 0;
    final initials = course.name.length >= 2 ? '${course.name[0].toUpperCase()}${course.name[1]}' : course.name;
    return SoftCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(children: [
        Container(
          width: 64,
          height: 68,
          alignment: Alignment.topCenter,
          decoration: BoxDecoration(color: edge, borderRadius: BorderRadius.circular(18)),
          child: Container(
            width: 64,
            height: 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(18)),
            child: Text(initials, style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w900)),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(
                child: Text(course.name,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(course.nativeName,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, color: AppColors.muted, fontWeight: FontWeight.w700)),
              ),
            ]),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 10,
                backgroundColor: AppColors.skySoft,
                color: AppColors.sky,
              ),
            ),
            const SizedBox(height: 8),
            Text('${course.completedCount} of ${course.lessonCount} lessons done',
                style: const TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 14)),
          ]),
        ),
        const SizedBox(width: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(color: AppColors.greenSoft, borderRadius: BorderRadius.circular(12)),
          child: Text(started ? 'Go' : 'Start',
              style: const TextStyle(color: AppColors.greenDark, fontWeight: FontWeight.w900, fontSize: 15)),
        ),
      ]),
    );
  }
}

/// Two-column grid of languages that don't have lessons yet.
class _SoonGrid extends StatelessWidget {
  const _SoonGrid({required this.courses, required this.onTap});

  final List<CourseSummary> courses;
  final ValueChanged<CourseSummary> onTap;

  @override
  Widget build(BuildContext context) => Column(children: [
        for (var start = 0; start < courses.length; start += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = start; i < start + 2; i++) ...[
                  if (i > start) const SizedBox(width: 12),
                  Expanded(
                    child: i < courses.length
                        ? _SoonTile(course: courses[i], colorIndex: i, onTap: () => onTap(courses[i]))
                        : const SizedBox(),
                  ),
                ],
              ]),
            ),
          ),
      ]);
}

class _SoonTile extends StatelessWidget {
  const _SoonTile({required this.course, required this.colorIndex, required this.onTap});

  final CourseSummary course;
  final int colorIndex;
  final VoidCallback onTap;

  // Soft tints, so planned languages read as "not yet" next to the bright active ones.
  static const _tints = [
    (Color(0xFFE3F0FB), AppColors.skyDark),
    (Color(0xFFE6F7EC), AppColors.greenDark),
    (Color(0xFFFFF0E3), Color(0xFFD9651B)),
    (Color(0xFFF1EAFB), Color(0xFF7B52C7)),
  ];

  @override
  Widget build(BuildContext context) {
    final (tint, ink) = _tints[colorIndex % _tints.length];
    final letters = course.name.replaceAll(RegExp(r'[^A-Za-z]'), '');
    final initials = letters.length >= 2 ? '${letters[0].toUpperCase()}${letters[1].toLowerCase()}' : letters;
    return Semantics(
      label: '${course.name}, coming soon',
      child: SoftCard(
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: tint, borderRadius: BorderRadius.circular(14)),
              child: Text(initials, style: TextStyle(color: ink, fontSize: 19, fontWeight: FontWeight.w900)),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(color: AppColors.goldSoft, borderRadius: BorderRadius.circular(8)),
              child: const Text('SOON',
                  style: TextStyle(
                      color: AppColors.goldDark, fontWeight: FontWeight.w900, fontSize: 11, letterSpacing: 0.8)),
            ),
          ]),
          const SizedBox(height: 10),
          Text(course.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900)),
          if (course.nativeName != course.name)
            Text(course.nativeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 13.5, color: AppColors.muted, fontWeight: FontWeight.w700)),
        ]),
      ),
    );
  }
}
