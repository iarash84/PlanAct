import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:planact/app/theme/planact_spacing.dart';
import 'package:planact/core/localization/planact_localizations.dart';

/// Reads the bundled registry only; no network or persistent state is involved.
class LicensesPage extends StatefulWidget {
  const LicensesPage({super.key, this.loadLicenses});

  final Stream<LicenseEntry> Function()? loadLicenses;

  @override
  State<LicensesPage> createState() => _LicensesPageState();
}

class _LicensesPageState extends State<LicensesPage> {
  late Future<Map<String, List<List<LicenseParagraph>>>> _licenses;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _licenses = _read();
  }

  Future<Map<String, List<List<LicenseParagraph>>>> _read() async {
    final packages = <String, List<List<LicenseParagraph>>>{};
    await for (final entry
        in widget.loadLicenses?.call() ?? LicenseRegistry.licenses) {
      final paragraphs = entry.paragraphs.toList(growable: false);
      for (final package in entry.packages.toSet()) {
        (packages[package] ??= []).add(paragraphs);
      }
    }
    return packages;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = planActL10n(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.licensesTitle)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: PlanActSpacing.contentWidth,
          ),
          child: FutureBuilder<Map<String, List<List<LicenseParagraph>>>>(
            future: _licenses,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return ListView(
                  padding: const EdgeInsets.all(PlanActSpacing.page),
                  children: [
                    Semantics(
                      liveRegion: true,
                      child: Text(l10n.licensesLoadError),
                    ),
                    const SizedBox(height: PlanActSpacing.sm),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => setState(_reload),
                        icon: const Icon(Icons.refresh),
                        label: Text(l10n.commonRetry),
                      ),
                    ),
                  ],
                );
              }
              final data = snapshot.data;
              if (data == null) {
                return Center(
                  child: CircularProgressIndicator(
                    semanticsLabel: l10n.licensesLoading,
                  ),
                );
              }
              final names = data.keys.toList()
                ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
              return ListView.builder(
                padding: const EdgeInsets.all(PlanActSpacing.page),
                itemCount: names.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: PlanActSpacing.lg),
                      child: Text(
                        names.isEmpty
                            ? l10n.licensesEmpty
                            : l10n.licensesIntroduction,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  final name = names[index - 1];
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsetsDirectional.symmetric(
                        horizontal: PlanActSpacing.lg,
                        vertical: PlanActSpacing.sm,
                      ),
                      title: Text(name, textDirection: TextDirection.ltr),
                      trailing: const Icon(Icons.arrow_forward_ios),
                      onTap: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (context) => _LicenseTextPage(
                            name: name,
                            entries: data[name]!,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _LicenseTextPage extends StatelessWidget {
  const _LicenseTextPage({required this.name, required this.entries});

  final String name;
  final List<List<LicenseParagraph>> entries;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(name, textDirection: TextDirection.ltr)),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: PlanActSpacing.contentWidth,
        ),
        child: SelectionArea(
          child: ListView.separated(
            padding: const EdgeInsets.all(PlanActSpacing.page),
            itemCount: entries.length,
            separatorBuilder: (context, index) => const Padding(
              padding: EdgeInsets.symmetric(vertical: PlanActSpacing.lg),
              child: Divider(),
            ),
            itemBuilder: (context, index) => Card(
              child: Padding(
                padding: const EdgeInsets.all(PlanActSpacing.lg),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final paragraph in entries[index])
                      Padding(
                        padding: const EdgeInsets.only(
                          bottom: PlanActSpacing.md,
                        ),
                        child: Text(
                          paragraph.text,
                          textDirection: TextDirection.ltr,
                          textAlign:
                              paragraph.indent ==
                                  LicenseParagraph.centeredIndent
                              ? TextAlign.center
                              : TextAlign.start,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
