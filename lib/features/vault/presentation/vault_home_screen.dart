import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vaultkey_auth/app/app_controller.dart';
import 'package:vaultkey_auth/core/models.dart';
import 'package:vaultkey_auth/features/generator/presentation/password_generator_screen.dart';
import 'package:vaultkey_auth/features/vault/presentation/settings_screen.dart';
import 'package:vaultkey_auth/features/vault/presentation/vault_entry_editor_screen.dart';
import 'package:vaultkey_auth/features/vault/presentation/widgets/vault_entry_card.dart';

class VaultHomeScreen extends ConsumerStatefulWidget {
  const VaultHomeScreen({super.key});

  @override
  ConsumerState<VaultHomeScreen> createState() => _VaultHomeScreenState();
}

class _VaultHomeScreenState extends ConsumerState<VaultHomeScreen> {
  final _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = ref.watch(appControllerProvider).value;
    final entries = appState?.entries ?? const <VaultEntry>[];
    final filteredEntries = entries
        .where((entry) {
          final searchable = '${entry.title} ${entry.username} ${entry.url}'
              .toLowerCase();
          return searchable.contains(_query.toLowerCase());
        })
        .toList(growable: false);

    return Scaffold(
      appBar: AppBar(
        title: const Text('VaultKey Auth'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Password generator',
            onPressed: _openGenerator,
            icon: const Icon(Icons.auto_awesome_rounded),
          ),
          IconButton(
            tooltip: 'Lock vault',
            onPressed: () => ref.read(appControllerProvider.notifier).lock(),
            icon: const Icon(Icons.lock_outline_rounded),
          ),
          IconButton(
            tooltip: 'Settings',
            onPressed: _openSettings,
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: TextField(
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                    decoration: InputDecoration(
                      hintText: 'Search your vault',
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Row(
                    children: <Widget>[
                      Text(
                        '${filteredEntries.length} '
                        '${filteredEntries.length == 1 ? 'entry' : 'entries'}',
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const Spacer(),
                      const Icon(Icons.shield_outlined, size: 16),
                      const SizedBox(width: 5),
                      Text(
                        'Encrypted locally',
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: filteredEntries.isEmpty
                      ? _EmptyVault(
                          hasEntries: entries.isNotEmpty,
                          onAdd: _openEditor,
                          onGenerate: _openGenerator,
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
                          itemCount: filteredEntries.length,
                          itemBuilder: (context, index) {
                            final entry = filteredEntries[index];
                            return VaultEntryCard(
                              entry: entry,
                              onTap: () => _openEditor(entry: entry),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: entries.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _openEditor,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add entry'),
            ),
    );
  }

  Future<void> _openEditor({VaultEntry? entry}) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => VaultEntryEditorScreen(entry: entry),
      ),
    );
  }

  Future<void> _openGenerator() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => const PasswordGeneratorScreen(),
      ),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (context) => const SettingsScreen()),
    );
  }
}

class _EmptyVault extends StatelessWidget {
  const _EmptyVault({
    required this.hasEntries,
    required this.onAdd,
    required this.onGenerate,
  });

  final bool hasEntries;
  final VoidCallback onAdd;
  final VoidCallback onGenerate;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 82,
              height: 82,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(26),
              ),
              child: Icon(
                hasEntries ? Icons.search_off_rounded : Icons.key_off_rounded,
                size: 42,
                color: colorScheme.onPrimaryContainer,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              hasEntries ? 'No matching entries' : 'Your vault is empty',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              hasEntries
                  ? 'Try a different title, username, or website.'
                  : 'Add your first login or generate a strong password.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 22),
            if (!hasEntries) ...<Widget>[
              FilledButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Add entry'),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onGenerate,
                icon: const Icon(Icons.auto_awesome_rounded),
                label: const Text('Generate password'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
