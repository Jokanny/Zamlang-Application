import 'package:flutter/material.dart';

import '../models.dart';
import '../theme.dart';

/// The answer area for one exercise. Reports the learner's current answer
/// through [onChanged]; [enabled] is false once the answer has been checked.
class ExerciseInput extends StatelessWidget {
  const ExerciseInput({
    super.key,
    required this.exercise,
    required this.enabled,
    required this.onChanged,
    required this.onSubmit,
    required this.onSpeak,
  });

  final Exercise exercise;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  /// Plays a pronunciation clip URL.
  final ValueChanged<String> onSpeak;

  @override
  Widget build(BuildContext context) => switch (exercise.type) {
        ExerciseType.multipleChoice => MultipleChoice(
            options: exercise.options,
            audio: exercise.optionAudio,
            enabled: enabled,
            onChanged: onChanged,
            onSpeak: onSpeak,
          ),
        ExerciseType.translate => TranslateInput(enabled: enabled, onChanged: onChanged, onSubmit: onSubmit),
        ExerciseType.wordBank => WordBank(
            tiles: exercise.tiles,
            audio: exercise.tileAudio,
            enabled: enabled,
            onChanged: onChanged,
            onSpeak: onSpeak,
          ),
      };
}

/// Pick one option. Options in the course language are read aloud when picked.
class MultipleChoice extends StatefulWidget {
  const MultipleChoice({
    super.key,
    required this.options,
    required this.enabled,
    required this.onChanged,
    this.audio = const {},
    this.onSpeak,
  });

  final List<String> options;
  final Map<String, String> audio;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSpeak;

  @override
  State<MultipleChoice> createState() => _MultipleChoiceState();
}

class _MultipleChoiceState extends State<MultipleChoice> {
  int? _selected;

  Widget _tile(int i, String option) => Tile(
        label: option,
        selected: _selected == i,
        large: true,
        centered: true,
        hasAudio: widget.audio.containsKey(option),
        onTap: widget.enabled
            ? () {
                setState(() => _selected = i);
                widget.onChanged(option);
                final clip = widget.audio[option];
                if (clip != null) widget.onSpeak?.call(clip);
              }
            : null,
      );

  @override
  Widget build(BuildContext context) {
    // Two columns of short options, like answer cards; long sentences get a row each.
    final columns = widget.options.every((o) => o.length <= 22) ? 2 : 1;
    final rows = <Widget>[];
    for (var start = 0; start < widget.options.length; start += columns) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            for (var i = start; i < start + columns; i++) ...[
              if (i > start) const SizedBox(width: 12),
              Expanded(child: i < widget.options.length ? _tile(i, widget.options[i]) : const SizedBox()),
            ],
          ]),
        ),
      ));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

class TranslateInput extends StatelessWidget {
  const TranslateInput({super.key, required this.enabled, required this.onChanged, required this.onSubmit});

  final bool enabled;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) => TextField(
        enabled: enabled,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.none,
        textInputAction: TextInputAction.done,
        style: const TextStyle(fontSize: 18),
        decoration: const InputDecoration(hintText: 'Type your answer'),
        onChanged: onChanged,
        onSubmitted: (_) => onSubmit(),
      );
}

/// Build a sentence by tapping word tiles. A used tile leaves a grey
/// placeholder in the bank; tapping it in the sentence sends it back. A word
/// is read aloud when it is added to the sentence.
class WordBank extends StatefulWidget {
  const WordBank({
    super.key,
    required this.tiles,
    required this.enabled,
    required this.onChanged,
    this.audio = const {},
    this.onSpeak,
  });

  final List<String> tiles;
  final Map<String, String> audio;
  final bool enabled;
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSpeak;

  @override
  State<WordBank> createState() => _WordBankState();
}

class _WordBankState extends State<WordBank> {
  final _picked = <int>[];

  void _toggle(int tile) {
    final adding = !_picked.contains(tile);
    setState(() => adding ? _picked.add(tile) : _picked.remove(tile));
    final clip = widget.audio[widget.tiles[tile]];
    if (adding && clip != null) widget.onSpeak?.call(clip);
    widget.onChanged(_picked.map((i) => widget.tiles[i]).join(' '));
  }

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The sentence being built sits on a soft answer strip.
          Container(
            constraints: const BoxConstraints(minHeight: 76),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.skySoft.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.sky.withValues(alpha: 0.35), width: 1.5),
            ),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (final i in _picked) Tile(label: widget.tiles[i], onTap: widget.enabled ? () => _toggle(i) : null),
            ]),
          ),
          const SizedBox(height: 24),
          Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
            for (final (i, word) in widget.tiles.indexed)
              _picked.contains(i)
                  ? Tile(label: word, placeholder: true)
                  : Tile(label: word, onTap: widget.enabled ? () => _toggle(i) : null),
          ]),
        ],
      );
}


/// A tappable answer tile: white with a soft shadow, mint when selected.
class Tile extends StatelessWidget {
  const Tile({
    super.key,
    required this.label,
    this.onTap,
    this.selected = false,
    this.placeholder = false,
    this.large = false,
    this.centered = false,
    this.hasAudio = false,
  });

  final String label;
  final VoidCallback? onTap;
  final bool selected;
  final bool placeholder;
  final bool large;
  final bool centered;

  /// Shows a small speaker icon: tapping the tile also reads it aloud.
  final bool hasAudio;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    if (placeholder) {
      // Keeps the tile's size but hides the word.
      return Container(
        padding: EdgeInsets.symmetric(horizontal: 14, vertical: large ? 16 : 10),
        decoration: BoxDecoration(color: const Color(0xFFEDF1F5), borderRadius: radius),
        child: Text(label,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: Colors.transparent)),
      );
    }
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: selected
            ? [BoxShadow(color: AppColors.green.withValues(alpha: 0.18), blurRadius: 14, offset: const Offset(0, 4))]
            : softShadow,
      ),
      child: Material(
        color: selected ? AppColors.greenSoft : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: selected ? AppColors.green : AppColors.line, width: selected ? 2 : 1.5),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: large ? 18 : 11),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: centered ? MainAxisAlignment.center : MainAxisAlignment.start,
              children: [
                Flexible(
                  child: Text(
                    label,
                    textAlign: centered ? TextAlign.center : TextAlign.start,
                    style: TextStyle(
                      fontSize: large ? 18 : 17,
                      fontWeight: FontWeight.w800,
                      color: selected ? AppColors.greenDark : AppColors.ink,
                    ),
                  ),
                ),
                if (hasAudio) ...[
                  const SizedBox(width: 8),
                  Icon(Icons.volume_up_rounded, size: 20, color: selected ? AppColors.greenDark : AppColors.sky),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
