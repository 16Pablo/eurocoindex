import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/app_constants.dart';
import '../models/coin.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../utils/adaptive_layout.dart';
import '../widgets/coin_image.dart';
import 'coin_detail_screen.dart';

const _statisticsExpansionShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.all(Radius.circular(AppTheme.cardRadius)),
);

class StatisticsScreen extends StatelessWidget {
  const StatisticsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(title: const Text('Estadísticas')),
      body: switch (provider.state) {
        LoadingState.loading ||
        LoadingState.idle => const Center(child: CircularProgressIndicator()),
        LoadingState.error => _StatisticsError(
          message: provider.errorMessage,
          onRetry: provider.loadData,
        ),
        LoadingState.loaded => _StatisticsContent(provider: provider),
      },
    );
  }
}

class _StatisticsContent extends StatelessWidget {
  const _StatisticsContent({required this.provider});

  final AppProvider provider;

  @override
  Widget build(BuildContext context) {
    final emittedCoins = provider.allCoins
        .where((coin) => coin.emitida)
        .toList();
    final normalCoins = emittedCoins.where((coin) => !coin.conm).toList();
    final commemorativeCoins = emittedCoins.where((coin) => coin.conm).toList();
    final normalCountries = _countryProgress(normalCoins, provider);
    final commemorativeSeries = _seriesProgress(commemorativeCoins, provider);
    final commemorativeYears = _yearProgress(commemorativeCoins, provider);
    final normalValues = _valueProgress(normalCoins, provider);
    final rarestCatalog = _rarestCoins(emittedCoins);
    final rarestCollected = _rarestCoins(
      emittedCoins.where((coin) => provider.isCollected(coin.id)).toList(),
    );
    final collected = provider.countCollected(emittedCoins);

    final layout = AdaptiveLayout.of(context);
    final maxWidth = layout.useNavigationRail ? 1120.0 : 860.0;
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            _CollectionSummary(
              collected: collected,
              total: emittedCoins.length,
            ),
            _MedalSection(
              title: 'Tipos de moneda',
              entries: [
                _ProgressEntry(
                  label: 'Normales',
                  collected: provider.countCollected(normalCoins),
                  total: normalCoins.length,
                  icon: Icons.toll,
                ),
                _ProgressEntry(
                  label: 'Conmemorativas',
                  collected: provider.countCollected(commemorativeCoins),
                  total: commemorativeCoins.length,
                  icon: Icons.stars_outlined,
                ),
              ],
            ),
            _MedalSection(
              title: 'Países · monedas normales',
              entries: normalCountries,
              showFlags: true,
            ),
            _MedalSection(
              title: 'Series · conmemorativas',
              entries: commemorativeSeries,
            ),
            _MedalSection(
              title: 'Años conmemorativos',
              entries: commemorativeYears,
            ),
            _MedalSection(title: 'Valores', entries: normalValues),
            const _SectionTitle('Hallazgos raros'),
            _RarestCoinsCard(title: 'De mi colección', coins: rarestCollected),
            _RarestCoinsCard(title: 'Del catálogo', coins: rarestCatalog),
          ],
        ),
      ),
    );
  }
}

class _ProgressEntry {
  const _ProgressEntry({
    required this.label,
    required this.collected,
    required this.total,
    this.image,
    this.icon = Icons.workspace_premium_outlined,
  });

  final String label;
  final int collected;
  final int total;
  final String? image;
  final IconData icon;
}

List<_ProgressEntry> _countryProgress(List<Coin> coins, AppProvider provider) {
  final groups = <String, List<Coin>>{};
  for (final coin in coins) {
    groups.putIfAbsent(coin.idPais, () => []).add(coin);
  }
  final entries = groups.entries.map((entry) {
    final firstCoin = entry.value.first;
    return _ProgressEntry(
      label: firstCoin.paisES,
      image: firstCoin.flag,
      icon: Icons.flag_outlined,
      collected: provider.countCollected(entry.value),
      total: entry.value.length,
    );
  }).toList()..sort((a, b) => a.label.compareTo(b.label));
  return entries;
}

List<_ProgressEntry> _seriesProgress(List<Coin> coins, AppProvider provider) {
  final groups = <String, List<Coin>>{};
  for (final coin in coins) {
    final seriesId = coin.idSerie;
    if (seriesId == null || seriesId.isEmpty) continue;
    groups.putIfAbsent(seriesId, () => []).add(coin);
  }
  final entries = groups.entries.map((entry) {
    final firstCoin = entry.value.first;
    return _ProgressEntry(
      label: firstCoin.descrSerieES ?? entry.key,
      collected: provider.countCollected(entry.value),
      total: entry.value.length,
      icon: Icons.collections_bookmark_outlined,
    );
  }).toList()..sort((a, b) => a.label.compareTo(b.label));
  return entries;
}

List<_ProgressEntry> _yearProgress(List<Coin> coins, AppProvider provider) {
  final groups = <int, List<Coin>>{};
  for (final coin in coins) {
    groups.putIfAbsent(coin.anoInicio, () => []).add(coin);
  }
  final years = groups.keys.toList()..sort();
  return [
    for (final year in years)
      _ProgressEntry(
        label: '$year',
        collected: provider.countCollected(groups[year]!),
        total: groups[year]!.length,
        icon: Icons.calendar_month_outlined,
      ),
  ];
}

List<_ProgressEntry> _valueProgress(List<Coin> coins, AppProvider provider) {
  return [
    for (final value in AppConstants.allValues)
      if (coins.any((coin) => coin.valor == value))
        _ProgressEntry(
          label: AppConstants.valueLabels[value]!,
          collected: provider.countCollected(
            coins.where((coin) => coin.valor == value).toList(),
          ),
          total: coins.where((coin) => coin.valor == value).length,
          icon: Icons.euro,
        ),
  ];
}

List<Coin> _rarestCoins(List<Coin> coins) {
  final ratedCoins =
      coins
          .where((coin) => coin.hasNumericRarity && _rarityValue(coin) != null)
          .toList()
        ..sort((a, b) {
          final rarityComparison = _rarityValue(b)!.compareTo(_rarityValue(a)!);
          return rarityComparison != 0
              ? rarityComparison
              : a.id.compareTo(b.id);
        });
  return ratedCoins.take(5).toList();
}

double? _rarityValue(Coin coin) {
  final rarity = coin.rareza?.replaceAll('%', '').replaceAll(',', '.').trim();
  return rarity == null ? null : double.tryParse(rarity);
}

class _CollectionSummary extends StatelessWidget {
  const _CollectionSummary({required this.collected, required this.total});

  final int collected;
  final int total;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final missing = total - collected;
    final progress = total == 0 ? 0.0 : collected / total;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            const compact = 320.0;
            final stackContent = constraints.maxWidth < compact;
            final progressCircle = SizedBox(
              width: 160,
              height: 160,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  CircularProgressIndicator(
                    value: progress,
                    strokeWidth: 9,
                    strokeCap: StrokeCap.round,
                    backgroundColor: colorScheme.surfaceContainerHighest,
                    color: progress == 1
                        ? colorScheme.tertiary
                        : colorScheme.primary,
                  ),
                  Text(
                    '${(progress * 100).round()}%',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            );
            final summary = Column(
              crossAxisAlignment: stackContent
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                Text(
                  'Mi colección',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$collected de $total monedas obtenidas',
                  style: textTheme.bodyLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  '$missing por descubrir',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            );

            if (stackContent) {
              return Column(
                children: [progressCircle, const SizedBox(height: 16), summary],
              );
            }

            return Row(
              children: [
                progressCircle,
                const SizedBox(width: 16),
                Expanded(child: summary),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
    );
  }
}

enum _MedalTier { locked, bronze, silver, gold, platinum }

class _MedalStep {
  const _MedalStep(this.tier, this.target);

  final _MedalTier tier;
  final int target;
}

List<_MedalStep> _medalSteps(int total) {
  if (total <= 0) return const [];

  final candidates = [
    _MedalStep(_MedalTier.bronze, (total * 0.25).ceil()),
    _MedalStep(_MedalTier.silver, (total * 0.5).ceil()),
    _MedalStep(_MedalTier.gold, (total * 0.75).ceil()),
    _MedalStep(_MedalTier.platinum, total),
  ];
  final steps = <_MedalStep>[];
  for (final step in candidates) {
    if (steps.isNotEmpty && steps.last.target == step.target) {
      steps[steps.length - 1] = step;
    } else {
      steps.add(step);
    }
  }
  return steps;
}

_MedalTier _currentMedalTier(_ProgressEntry entry) {
  var currentTier = _MedalTier.locked;
  for (final step in _medalSteps(entry.total)) {
    if (entry.collected < step.target) break;
    currentTier = step.tier;
  }
  return currentTier;
}

_MedalStep? _nextMedalStep(_ProgressEntry entry) {
  for (final step in _medalSteps(entry.total)) {
    if (entry.collected < step.target) return step;
  }
  return null;
}

String _medalTierLabel(_MedalTier tier) => switch (tier) {
  _MedalTier.locked => 'Sin nivel',
  _MedalTier.bronze => 'Bronce',
  _MedalTier.silver => 'Plata',
  _MedalTier.gold => 'Oro',
  _MedalTier.platinum => 'Platino',
};

Color _medalTierColor(ColorScheme scheme, _MedalTier tier) => switch (tier) {
  _MedalTier.locked => scheme.outlineVariant,
  _MedalTier.bronze => scheme.secondary,
  _MedalTier.silver => scheme.tertiary,
  _MedalTier.gold || _MedalTier.platinum => scheme.primary,
};

Color _medalContainerColor(ColorScheme scheme, _MedalTier tier) =>
    switch (tier) {
      _MedalTier.locked => scheme.surfaceContainerHighest,
      _MedalTier.bronze => scheme.secondaryContainer,
      _MedalTier.silver => scheme.tertiaryContainer,
      _MedalTier.gold => scheme.primaryContainer,
      _MedalTier.platinum => scheme.primary,
    };

Color _medalOnContainerColor(ColorScheme scheme, _MedalTier tier) =>
    switch (tier) {
      _MedalTier.locked => scheme.onSurfaceVariant,
      _MedalTier.bronze => scheme.onSecondaryContainer,
      _MedalTier.silver => scheme.onTertiaryContainer,
      _MedalTier.gold => scheme.onPrimaryContainer,
      _MedalTier.platinum => scheme.onPrimary,
    };

class _MedalSection extends StatelessWidget {
  const _MedalSection({
    required this.title,
    required this.entries,
    this.showFlags = false,
  });

  final String title;
  final List<_ProgressEntry> entries;
  final bool showFlags;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final completed = entries
        .where((entry) => entry.total > 0 && entry.collected == entry.total)
        .length;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Card(
        margin: EdgeInsets.zero,
        child: ExpansionTile(
          initiallyExpanded: false,
          shape: _statisticsExpansionShape,
          collapsedShape: _statisticsExpansionShape,
          clipBehavior: Clip.antiAlias,
          title: Text(
            title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text('$completed de ${entries.length} completas'),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          children: [
            if (entries.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Text(
                  'No hay medallas disponibles en esta categoría',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = (constraints.maxWidth / 160)
                      .floor()
                      .clamp(2, 4)
                      .toInt();
                  return GridView.builder(
                    padding: EdgeInsets.zero,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: entries.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      mainAxisExtent: 174,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemBuilder: (context, index) =>
                        _MedalCard(entry: entries[index], showFlag: showFlags),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _MedalCard extends StatelessWidget {
  const _MedalCard({required this.entry, required this.showFlag});

  final _ProgressEntry entry;
  final bool showFlag;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final progress = entry.total == 0 ? 0.0 : entry.collected / entry.total;
    final tier = _currentMedalTier(entry);
    final tierColor = _medalTierColor(colorScheme, tier);
    final ringColor = tier == _MedalTier.locked
        ? colorScheme.primary
        : tierColor;
    final tierContainerColor = _medalContainerColor(colorScheme, tier);
    final tierContentColor = _medalOnContainerColor(colorScheme, tier);

    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: () => _showMedalDetails(context, entry),
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 68,
                height: 68,
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: progress),
                  duration: const Duration(milliseconds: 450),
                  curve: Curves.easeOutCubic,
                  builder: (context, animatedProgress, _) => Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: animatedProgress,
                        strokeWidth: tier == _MedalTier.platinum ? 5 : 4,
                        backgroundColor: colorScheme.outlineVariant,
                        color: ringColor,
                      ),
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: tierContainerColor,
                          shape: BoxShape.circle,
                        ),
                        child: showFlag && entry.image != null
                            ? CoinImage(
                                filename: entry.image,
                                type: CoinImageType.flag,
                                width: 32,
                                height: 22,
                              )
                            : Icon(
                                entry.icon,
                                size: 24,
                                color: tierContentColor,
                              ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                entry.label,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                _medalTierLabel(tier),
                style: textTheme.labelMedium?.copyWith(
                  color: tier == _MedalTier.locked
                      ? colorScheme.onSurfaceVariant
                      : tierColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                '${entry.collected}/${entry.total}',
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

void _showMedalDetails(BuildContext context, _ProgressEntry entry) {
  final tier = _currentMedalTier(entry);
  final nextStep = _nextMedalStep(entry);
  final colorScheme = Theme.of(context).colorScheme;

  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) {
      final textTheme = Theme.of(context).textTheme;
      final nextLevelMessage = nextStep == null
          ? 'Has alcanzado el nivel Platino.'
          : 'Te faltan ${nextStep.target - entry.collected} monedas para '
                'el nivel ${_medalTierLabel(nextStep.tier)}.';

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: _medalContainerColor(colorScheme, tier),
                    foregroundColor: _medalOnContainerColor(colorScheme, tier),
                    child: Icon(entry.icon),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(entry.label, style: textTheme.titleLarge),
                        Text(
                          _medalTierLabel(tier),
                          style: textTheme.bodyMedium?.copyWith(
                            color: _medalTierColor(colorScheme, tier),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                '${entry.collected} de ${entry.total} monedas obtenidas.',
                style: textTheme.bodyLarge,
              ),
              const SizedBox(height: 8),
              Text(
                entry.total == 0
                    ? 'Aún no hay monedas disponibles para esta medalla.'
                    : nextLevelMessage,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FilledButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _RarestCoinsCard extends StatelessWidget {
  const _RarestCoinsCard({required this.title, required this.coins});

  final String title;
  final List<Coin> coins;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        initiallyExpanded: false,
        shape: _statisticsExpansionShape,
        collapsedShape: _statisticsExpansionShape,
        clipBehavior: Clip.antiAlias,
        title: Text(title),
        children: coins.isEmpty
            ? [
                const ListTile(
                  title: Text('No hay monedas con rareza disponible'),
                ),
              ]
            : [
                for (var index = 0; index < coins.length; index++)
                  _RareCoinRow(rank: index + 1, coin: coins[index]),
              ],
      ),
    );
  }
}

class _RareCoinRow extends StatelessWidget {
  const _RareCoinRow({required this.rank, required this.coin});

  final int rank;
  final Coin coin;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: SizedBox(
        width: 56,
        child: Row(
          children: [
            Text('$rank.', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(width: 6),
            CoinImage(filename: coin.imageCoin, width: 36, height: 36),
          ],
        ),
      ),
      title: Text(
        coin.conm
            ? (coin.titulo ?? coin.descrSerieES ?? '')
            : coin.descrSerieES ?? '',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text('${coin.paisES} · ${coin.yearRange}'),
      trailing: Text(
        coin.rareza ?? '',
        style: Theme.of(context).textTheme.labelLarge
            ?.copyWith(fontWeight: FontWeight.bold),
      ),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => CoinDetailScreen(coin: coin)),
      ),
    );
  }
}

class _StatisticsError extends StatelessWidget {
  const _StatisticsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
