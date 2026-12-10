import 'package:flutter/material.dart';

import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, required this.state});

  final AppState state;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _username = TextEditingController();
  final _displayName = TextEditingController();
  final _password = TextEditingController();
  bool _signup = true;
  bool _showForm = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _displayName.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _username.text.trim();
    final password = _password.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter a username and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_signup) {
        await widget.state.signup(username, _displayName.text.trim(), password);
      } else {
        await widget.state.login(username, password);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openForm(bool signup) => setState(() {
        _signup = signup;
        _error = null;
        _showForm = true;
      });

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.white,
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: _showForm ? _form() : _welcome(),
        ),
      );

  /// First screen: what the app is, and a way in.
  Widget _welcome() => SkyBackground(
        key: const ValueKey('welcome'),
        skyHeight: 0.78,
        child: SafeArea(
          child: _FillPage(
            maxWidth: 480,
            top: [
              const Align(
                alignment: Alignment.centerLeft,
                child: Pill(icon: Icons.verified_user_rounded, label: 'Made for kids · 100% safe'),
              ),
              const SizedBox(height: 16),
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Learn '),
                  _accent('Bemba'),
                  const TextSpan(text: ' and '),
                  _accent('Nyanja'),
                  const TextSpan(text: ' the fun way'),
                ]),
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, height: 1.15, letterSpacing: -0.5),
              ),
              const SizedBox(height: 8),
              const Text('Short lessons, real voices and a new word every day.',
                  style: TextStyle(fontSize: 17, color: AppColors.muted, fontWeight: FontWeight.w600)),
            ],
            hero: const _WelcomeHero(),
            bottom: [
              FilledButton(onPressed: () => _openForm(true), child: const Text("Let's get started")),
              const SizedBox(height: 12),
              OutlinedButton(onPressed: () => _openForm(false), child: const Text('I already have an account')),
            ],
          ),
        ),
      );

  static TextSpan _accent(String text) => TextSpan(text: text, style: const TextStyle(color: AppColors.sky));

  /// Sign up / log in form.
  Widget _form() => SkyBackground(
        key: const ValueKey('form'),
        skyHeight: 0.45,
        child: SafeArea(
          child: ScrollPage(
            maxWidth: 480,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: HeaderButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onPressed: () => setState(() => _showForm = false),
                ),
              ),
              const SizedBox(height: 8),
              Center(child: Mascot(_signup ? '🧒🏾' : '👋🏾', size: 72)),
              const SizedBox(height: 4),
              Text(_signup ? 'Create your account' : 'Welcome back!',
                  textAlign: TextAlign.center, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text(_signup ? 'Save your stars and streaks.' : 'Log in to keep your streak going.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, color: AppColors.muted, fontWeight: FontWeight.w600)),
              const SizedBox(height: 22),
              SoftCard(
                padding: const EdgeInsets.all(20),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Sign up')),
                      ButtonSegment(value: false, label: Text('Log in')),
                    ],
                    selected: {_signup},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => setState(() {
                      _signup = s.first;
                      _error = null;
                    }),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _username,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.username],
                    decoration: const InputDecoration(
                        labelText: 'Username', prefixIcon: Icon(Icons.person_rounded, color: AppColors.sky)),
                  ),
                  if (_signup) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _displayName,
                      textInputAction: TextInputAction.next,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                          labelText: 'Your name (shown in the app)',
                          prefixIcon: Icon(Icons.badge_rounded, color: AppColors.sky)),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    autofillHints: [_signup ? AutofillHints.newPassword : AutofillHints.password],
                    decoration: InputDecoration(
                      labelText: 'Password',
                      prefixIcon: const Icon(Icons.lock_rounded, color: AppColors.sky),
                      helperText: _signup ? 'At least 8 characters' : null,
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(_error!, style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800)),
                  ],
                  const SizedBox(height: 20),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 3))
                        : Text(_signup ? 'Create account' : 'Log in'),
                  ),
                ]),
              ),
            ],
          ),
        ),
      );
}

/// A page that fills the screen: [top] content, a [hero] that takes the
/// space left over, and [bottom] buttons pinned to the bottom.
class _FillPage extends StatelessWidget {
  const _FillPage({required this.top, required this.hero, required this.bottom, this.maxWidth = 480});

  final List<Widget> top;
  final Widget hero;
  final List<Widget> bottom;
  final double maxWidth;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final side = ((box.maxWidth - maxWidth) / 2).clamp(0.0, double.infinity) + 20;
        // Normally everything fits on one screen and the hero shrinks to the
        // space left. Only very short screens scroll, with a smaller hero.
        final fits = box.maxHeight >= 560;
        final column = Padding(
          padding: EdgeInsets.fromLTRB(side, 20, side, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ...top,
            if (fits)
              Expanded(child: FittedBox(fit: BoxFit.scaleDown, child: hero))
            else
              SizedBox(height: 220, child: FittedBox(child: hero)),
            ...bottom,
          ]),
        );
        return fits ? column : SingleChildScrollView(child: column);
      });
}

/// Mascot standing on word blocks, with greetings floating around.
class _WelcomeHero extends StatelessWidget {
  const _WelcomeHero();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: SizedBox(
          width: 320,
          height: 330,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
            Positioned(left: 8, bottom: 0, child: _Block(label: 'Moni', height: 110, width: 92)),
            Positioned(right: 4, bottom: 0, child: _Block(label: 'Zikomo', height: 80, width: 96)),
            // The mascot stands on the middle block, so it has no label.
            Positioned(bottom: 0, child: _Block(label: '', height: 150, width: 130, big: true)),
            Positioned(bottom: 162, child: Text('🙋🏾', style: TextStyle(fontSize: 120, height: 1.1))),
            Positioned(left: 0, top: 24, child: _FloatingWord('Mwapoleni!', AppColors.green)),
            Positioned(right: 0, top: 64, child: _FloatingWord('Muli shani?', AppColors.orange)),
          ]),
        ),
      );
}

class _Block extends StatelessWidget {
  const _Block({required this.label, required this.height, required this.width, this.big = false});

  final String label;
  final double height;
  final double width;
  final bool big;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        height: height + 26,
        child: Stack(alignment: Alignment.topCenter, children: [
          Positioned(
            top: 13,
            bottom: 0,
            left: 0,
            right: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [AppColors.sky.withValues(alpha: 0.45), AppColors.sky.withValues(alpha: 0.08)],
                ),
              ),
            ),
          ),
          Container(
            width: width,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.sky,
              borderRadius: BorderRadius.all(Radius.elliptical(width / 2, 15)),
              boxShadow: [BoxShadow(color: AppColors.skyDark.withValues(alpha: 0.4), offset: const Offset(0, 3))],
            ),
            child: Text(label,
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w900, fontSize: big ? 20 : 14, letterSpacing: 0.2)),
          ),
        ]),
      );
}

class _FloatingWord extends StatelessWidget {
  const _FloatingWord(this.word, this.color);

  final String word;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(14),
            topRight: Radius.circular(14),
            bottomRight: Radius.circular(14),
            bottomLeft: Radius.circular(4),
          ),
          boxShadow: softShadow,
        ),
        child: Text(word, style: TextStyle(color: color, fontWeight: FontWeight.w900, fontSize: 15)),
      );
}
