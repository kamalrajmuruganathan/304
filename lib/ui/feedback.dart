// ============================================================================
// Fenêtre « Donner mon avis » : note de 1 à 5 + texte libre (1 000 caractères).
// ============================================================================
import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../net/feedback.dart';
import 'skin.dart';

Future<void> showFeedbackDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _FeedbackDialog());

class _FeedbackDialog extends StatefulWidget {
  const _FeedbackDialog();
  @override
  State<_FeedbackDialog> createState() => _FeedbackDialogState();
}

class _FeedbackDialogState extends State<_FeedbackDialog> {
  final _text = TextEditingController();
  int? _note;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final l = AppLocalizations.of(context)!;
    if (_note == null && _text.text.trim().isEmpty) {
      setState(() => _error = l.fbEmpty);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await sendFeedback(
        note: _note,
        text: _text.text,
        lang: Localizations.localeOf(context).languageCode);
    if (!mounted) return;
    if (ok) {
      final messenger = ScaffoldMessenger.maybeOf(context);
      Navigator.of(context).pop();
      messenger?.showSnackBar(SnackBar(content: Text(l.fbThanks)));
    } else {
      setState(() {
        _busy = false;
        _error = l.fbError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return AlertDialog(
      key: const ValueKey('feedback-dialog'),
      scrollable: true,
      title: Text(l.fbTitle),
      content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.fbIntro, style: TextStyle(color: sk.dim, fontSize: 13)),
            const SizedBox(height: 12),
            Text(l.fbNote),
            Row(mainAxisSize: MainAxisSize.min, children: [
              for (var i = 1; i <= 5; i++)
                IconButton(
                  key: ValueKey('fb-star-$i'),
                  tooltip: '$i / 5',
                  onPressed: _busy ? null : () => setState(() => _note = i),
                  icon: Icon(
                      _note != null && i <= _note!
                          ? Icons.star
                          : Icons.star_border,
                      color: sk.accent),
                ),
            ]),
            TextField(
              key: const ValueKey('fb-text'),
              controller: _text,
              maxLines: 4,
              maxLength: 1000,
              decoration: InputDecoration(hintText: l.fbHint),
            ),
            if (_error != null)
              Text(_error!,
                  key: const ValueKey('fb-error'),
                  style: const TextStyle(color: Color(0xFFE5534B))),
          ]),
      actions: [
        TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(l.cancel)),
        FilledButton(
            key: const ValueKey('fb-send'),
            onPressed: _busy ? null : _send,
            child: Text(l.fbSend)),
      ],
    );
  }
}
