import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../utils/word_fields.dart';
import '../theme/app_theme.dart';
import '../theme/motion.dart';
import '../services/tts_service.dart';

class WordCard extends StatefulWidget {
  final Map<String, dynamic> word;
  final String wordId;
  final String listId;
  final String userId;

  /// ISO 639-1 code of the list's target language (preferred for TTS).
  final String? languageCode;

  /// Human-readable target language name (TTS fallback).
  final String? language;

  const WordCard({
    super.key,
    required this.word,
    required this.wordId,
    required this.listId,
    required this.userId,
    this.languageCode,
    this.language,
  });

  @override
  State<WordCard> createState() => _WordCardState();
}

class _WordCardState extends State<WordCard> {
  bool _isExpanded = false;

  static final BorderRadius _radius = BorderRadius.circular(14);

  void _speak() {
    HapticFeedback.selectionClick();
    TtsService.instance.speak(
      wordTarget(widget.word),
      languageCode: widget.languageCode,
      language: widget.language,
    );
  }

  @override
  Widget build(BuildContext context) {
    final isVerb = widget.word['isVerb'] ?? false;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: _radius,
        boxShadow: AppTheme.shadowSoft,
      ),
      child: ClipRRect(
        borderRadius: _radius,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => setState(() => _isExpanded = !_isExpanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 4,
                              children: [
                                Text(
                                  wordTarget(widget.word),
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: AppTheme.ink,
                                  ),
                                  softWrap: true,
                                ),
                                if (isVerb) _buildVerbPill(),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              wordNative(widget.word),
                              style: const TextStyle(
                                fontSize: 15,
                                color: AppTheme.inkMuted,
                              ),
                              softWrap: true,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        onPressed: _speak,
                        tooltip: 'Pronounce',
                        icon: const Icon(Icons.volume_up_rounded),
                        iconSize: 20,
                        color: AppTheme.indigo,
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                          width: 36,
                          height: 36,
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: Motion.base,
                    curve: Motion.enter,
                    alignment: Alignment.topCenter,
                    child:
                        (_isExpanded && isVerb)
                            ? Padding(
                              padding: const EdgeInsets.only(top: 10, right: 8),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  _buildTenseColumn(
                                    'Past',
                                    widget.word['past'],
                                  ),
                                  _buildTenseColumn(
                                    'Present',
                                    widget.word['present'],
                                  ),
                                  _buildTenseColumn(
                                    'Future',
                                    widget.word['future'],
                                  ),
                                ],
                              ),
                            )
                            : const SizedBox(width: double.infinity),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVerbPill() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppTheme.indigoLight,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        'verb',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppTheme.indigoDark,
        ),
      ),
    );
  }

  Widget _buildTenseColumn(String label, String? value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: AppTheme.inkMuted,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value ?? '-',
          style: const TextStyle(fontSize: 16, color: AppTheme.ink),
        ),
      ],
    );
  }
}
