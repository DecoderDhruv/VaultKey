import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/utils/clipboard_utils.dart';
import 'package:vaultkey_auth/core/widgets/security_banner.dart';
import 'package:vaultkey_auth/features/generator/password_generator_service.dart';
import 'package:vaultkey_auth/features/vault/presentation/vault_entry_editor_screen.dart';

class PasswordGeneratorScreen extends ConsumerStatefulWidget {
  const PasswordGeneratorScreen({super.key, this.returnPassword = false});

  /// When true, choosing a generated password returns its value to the caller.
  /// When false, the user can save it directly as a new vault entry.
  final bool returnPassword;

  @override
  ConsumerState<PasswordGeneratorScreen> createState() =>
      _PasswordGeneratorScreenState();
}

class _PasswordGeneratorScreenState
    extends ConsumerState<PasswordGeneratorScreen> {
  final _wordsController = TextEditingController(text: 'Happy');
  final _dateController = TextEditingController();

  PasswordGeneratorOptions _options = const PasswordGeneratorOptions();
  GeneratedPassword? _generated;

  @override
  void initState() {
    super.initState();
    _generate();
  }

  @override
  void dispose() {
    _wordsController.dispose();
    _dateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final generated = _generated;
    return Scaffold(
      appBar: AppBar(title: const Text('Password generator')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: <Color>[
                          colorScheme.primaryContainer,
                          colorScheme.tertiaryContainer,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          generated?.value ?? 'Generate a password',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(
                                fontFamily: 'monospace',
                                fontWeight: FontWeight.w800,
                                height: 1.5,
                              ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          generated == null
                              ? 'Use the controls below to create one.'
                              : '${generated.actualLength} characters • '
                                    '${generated.randomCharacterCount} random '
                                    'characters',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: generated == null
                                    ? null
                                    : () async {
                                        await ClipboardUtils.copy(
                                          generated.value,
                                        );
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            const SnackBar(
                                              content: Text('Password copied.'),
                                            ),
                                          );
                                        }
                                      },
                                icon: const Icon(Icons.copy_rounded),
                                label: const Text('Copy'),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: generated == null
                                    ? null
                                    : () => _usePassword(generated.value),
                                icon: Icon(
                                  widget.returnPassword
                                      ? Icons.check_rounded
                                      : Icons.save_alt_rounded,
                                ),
                                label: Text(
                                  widget.returnPassword ? 'Use' : 'Save',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const SecurityBanner(
                    icon: Icons.casino_outlined,
                    title: 'Cryptographically secure randomness',
                    message:
                        'Random characters come from the operating system '
                        'CSPRNG. Reference words and dates improve '
                        'memorability but do not replace random entropy.',
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Personal references',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _wordsController,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Reference words',
                      hintText: 'Happy, blue, sunrise',
                      helperText: 'Separate multiple words with commas.',
                      prefixIcon: Icon(Icons.psychology_alt_outlined),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _dateController,
                    keyboardType: TextInputType.datetime,
                    decoration: const InputDecoration(
                      labelText: 'Date or number (optional)',
                      hintText: '10052007',
                      prefixIcon: Icon(Icons.calendar_today_outlined),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    'Length',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Slider(
                          value: _options.length.toDouble(),
                          min: 12,
                          max: 48,
                          divisions: 36,
                          label: '${_options.length}',
                          onChanged: (value) {
                            setState(() {
                              _options = PasswordGeneratorOptions(
                                words: _options.words,
                                dateOrNumber: _options.dateOrNumber,
                                length: value.round(),
                                useUppercase: _options.useUppercase,
                                useLowercase: _options.useLowercase,
                                useDigits: _options.useDigits,
                                useSymbols: _options.useSymbols,
                                separator: _options.separator,
                                excludeAmbiguous: _options.excludeAmbiguous,
                                preserveWordCase: _options.preserveWordCase,
                              );
                            });
                          },
                          onChangeEnd: (_) => _generate(),
                        ),
                      ),
                      SizedBox(
                        width: 46,
                        child: Text(
                          '${_options.length}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Character types',
                    style: Theme.of(context).textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      FilterChip(
                        label: const Text('Uppercase'),
                        selected: _options.useUppercase,
                        onSelected: (value) =>
                            _updateOptions(useUppercase: value),
                      ),
                      FilterChip(
                        label: const Text('Lowercase'),
                        selected: _options.useLowercase,
                        onSelected: (value) =>
                            _updateOptions(useLowercase: value),
                      ),
                      FilterChip(
                        label: const Text('Digits'),
                        selected: _options.useDigits,
                        onSelected: (value) => _updateOptions(useDigits: value),
                      ),
                      FilterChip(
                        label: const Text('Symbols'),
                        selected: _options.useSymbols,
                        onSelected: (value) =>
                            _updateOptions(useSymbols: value),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  DropdownButtonFormField<String>(
                    initialValue: _options.separator,
                    decoration: const InputDecoration(
                      labelText: 'Separator',
                      prefixIcon: Icon(Icons.drag_handle_rounded),
                    ),
                    items: const <DropdownMenuItem<String>>[
                      DropdownMenuItem(value: '-', child: Text('Hyphen  -')),
                      DropdownMenuItem(
                        value: '_',
                        child: Text('Underscore  _'),
                      ),
                      DropdownMenuItem(value: '.', child: Text('Dot  .')),
                      DropdownMenuItem(value: '!', child: Text('Bang  !')),
                      DropdownMenuItem(value: '', child: Text('No separator')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        _updateOptions(separator: value);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _options.excludeAmbiguous,
                    onChanged: (value) =>
                        _updateOptions(excludeAmbiguous: value),
                    title: const Text('Exclude ambiguous characters'),
                    subtitle: const Text(
                      'Avoid characters such as I, l, 1, O, and 0.',
                    ),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _options.preserveWordCase,
                    onChanged: (value) =>
                        _updateOptions(preserveWordCase: value),
                    title: const Text('Keep reference words unchanged'),
                    subtitle: const Text('Turn off for random capitalization.'),
                  ),
                  const SizedBox(height: 18),
                  FilledButton.icon(
                    onPressed: _generate,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Generate new password'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _updateOptions({
    bool? useUppercase,
    bool? useLowercase,
    bool? useDigits,
    bool? useSymbols,
    String? separator,
    bool? excludeAmbiguous,
    bool? preserveWordCase,
  }) {
    setState(() {
      _options = PasswordGeneratorOptions(
        words: _options.words,
        dateOrNumber: _options.dateOrNumber,
        length: _options.length,
        useUppercase: useUppercase ?? _options.useUppercase,
        useLowercase: useLowercase ?? _options.useLowercase,
        useDigits: useDigits ?? _options.useDigits,
        useSymbols: useSymbols ?? _options.useSymbols,
        separator: separator ?? _options.separator,
        excludeAmbiguous: excludeAmbiguous ?? _options.excludeAmbiguous,
        preserveWordCase: preserveWordCase ?? _options.preserveWordCase,
      );
    });
    _generate();
  }

  void _generate() {
    final words = _wordsController.text
        .split(',')
        .map((word) => word.trim())
        .where((word) => word.isNotEmpty)
        .toList(growable: false);
    final date = _dateController.text.trim();
    final options = PasswordGeneratorOptions(
      words: words,
      dateOrNumber: date.isEmpty ? null : date,
      length: _options.length,
      useUppercase: _options.useUppercase,
      useLowercase: _options.useLowercase,
      useDigits: _options.useDigits,
      useSymbols: _options.useSymbols,
      separator: _options.separator,
      excludeAmbiguous: _options.excludeAmbiguous,
      preserveWordCase: _options.preserveWordCase,
    );
    try {
      final generated = ref
          .read(passwordGeneratorServiceProvider)
          .generate(options);
      setState(() => _generated = generated);
    } catch (_) {
      setState(() => _generated = null);
    }
  }

  Future<void> _usePassword(String password) async {
    if (widget.returnPassword) {
      Navigator.of(context).pop(password);
      return;
    }
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (context) => VaultEntryEditorScreen(initialPassword: password),
      ),
    );
    if (saved == true && mounted) {
      Navigator.of(context).pop(true);
    }
  }
}
