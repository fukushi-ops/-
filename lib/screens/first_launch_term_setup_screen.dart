import 'package:flutter/material.dart';

class FirstLaunchTermSetupScreen extends StatefulWidget {
  const FirstLaunchTermSetupScreen({
    super.key,
    required this.schoolYear,
    required this.onComplete,
  });

  final int schoolYear;
  final Future<void> Function(String termName) onComplete;

  @override
  State<FirstLaunchTermSetupScreen> createState() =>
      _FirstLaunchTermSetupScreenState();
}

class _FirstLaunchTermSetupScreenState
    extends State<FirstLaunchTermSetupScreen> {
  static const _termOptions = ['通年', '前期', '後期'];

  String _selectedTerm = '通年';
  bool _isSaving = false;
  String? _errorMessage;

  Future<void> _startWithTerm(String termName) async {
    if (_isSaving) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    try {
      await widget.onComplete(termName);
    } on Exception catch (error) {
      if (mounted) {
        setState(() => _errorMessage = '期間を設定できませんでした: $error');
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('最初に使う期間')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              '時間割や課題を管理する期間を選んでください。',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '${widget.schoolYear}年度',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            for (final term in _termOptions)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: Icon(
                    _selectedTerm == term
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  title: Text(term),
                  selected: _selectedTerm == term,
                  onTap: _isSaving
                      ? null
                      : () => setState(() => _selectedTerm = term),
                ),
              ),
            const SizedBox(height: 12),
            if (_errorMessage != null) ...[
              Text(
                _errorMessage!,
                style: TextStyle(color: theme.colorScheme.error),
              ),
              const SizedBox(height: 12),
            ],
            FilledButton(
              onPressed: _isSaving ? null : () => _startWithTerm(_selectedTerm),
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('この期間で始める'),
            ),
            TextButton(
              onPressed: _isSaving ? null : () => _startWithTerm('通年'),
              child: const Text('あとで決める（通年で始める）'),
            ),
            Text(
              '期間はあとからホーム画面上部で変更できます。',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
