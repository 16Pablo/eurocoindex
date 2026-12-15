import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/coin.dart';
import '../providers/app_provider.dart';
import '../utils/adaptive_layout.dart';
import '../widgets/coin_list_item.dart';
import '../widgets/expressive_popup_menu_button.dart';
import 'coin_detail_screen.dart';

enum _CommemorativeCoinOrder { oldestFirst, newestFirst }

class CoinListScreen extends StatefulWidget {
  final String title;
  final List<Coin>? coins;
  final Map<String, List<Coin>>? groupedCoins;
  final bool isCommemorative;

  const CoinListScreen({
    super.key,
    required this.title,
    this.coins,
    this.groupedCoins,
    this.isCommemorative = false,
  }) : assert(coins != null || groupedCoins != null);

  @override
  State<CoinListScreen> createState() => _CoinListScreenState();
}

class _CoinListScreenState extends State<CoinListScreen> {
  CollectionFilter _filter = CollectionFilter.all;
  String? _selectedSerie;
  Coin? _selectedCoin;

  List<String> get _serieKeys {
    if (widget.groupedCoins == null) return [];
    final keys = widget.groupedCoins!.keys.toList();
    // "Sin serie" siempre primero
    keys.sort((a, b) {
      if (a == 'Sin serie') return -1;
      if (b == 'Sin serie') return 1;
      return a.compareTo(b);
    });
    return keys;
  }

  List<Coin> get _displayCoins {
    final provider = context.read<AppProvider>();
    List<Coin> coins;
    if (widget.groupedCoins != null) {
      final key = _selectedSerie ?? _serieKeys.first;
      coins = widget.groupedCoins![key] ?? [];
    } else {
      coins = widget.coins!;
    }
    coins = List.of(coins);
    if (widget.isCommemorative) {
      coins.sort((a, b) {
        final chronologyCmp = a.sortKey.compareTo(b.sortKey);
        if (chronologyCmp != 0) {
          return provider.commCoinsNewestFirst
              ? -chronologyCmp
              : chronologyCmp;
        }
        final currentOrder = _compareCoin(a, b);
        return currentOrder != 0 ? currentOrder : a.id.compareTo(b.id);
      });
    } else {
      coins.sort(_compareCoin);
    }
    return provider.applyFilter(coins, _filter);
  }

  int _compareCoin(Coin a, Coin b) {
    // 1. Valor (de mayor a menor)
    final valorCmp = b.valor.compareTo(a.valor);
    if (valorCmp != 0) return valorCmp;
    // 2. Año de inicio (más antiguo primero)
    final anoCmp = a.anoInicio.compareTo(b.anoInicio);
    if (anoCmp != 0) return anoCmp;
    // 3. Fecha de emisión / DateSort (más antiguo primero)
    final dateCmp = a.sortKey.compareTo(b.sortKey);
    if (dateCmp != 0) return dateCmp;
    // 4. Título (alfabético A-Z)
    final titleA = a.titulo ?? a.descrSerieES ?? '';
    final titleB = b.titulo ?? b.descrSerieES ?? '';
    return titleA.compareTo(titleB);
  }

  @override
  void initState() {
    super.initState();
    if (_serieKeys.isNotEmpty) _selectedSerie = _serieKeys.first;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final coins = _displayCoins;
    final layout = AdaptiveLayout.of(context);
    final split = layout.computeTwoPaneSplit(
      layout.width,
      minLeftWidth: 280,
      minRightWidth: 320,
      fallbackLeftRatio: 0.42,
      fallbackMinLeft: 320,
      fallbackMaxLeft: 430,
      fallbackGap: 1,
      minCombinedWidth: 700,
    );

    Coin? effectiveSelected;
    if (split != null && coins.isNotEmpty) {
      if (_selectedCoin != null &&
          coins.any((c) => c.id == _selectedCoin!.id)) {
        effectiveSelected = _selectedCoin;
      } else {
        effectiveSelected = coins.first;
      }
    }

    final bottomFilter = _BottomFilter(
      selected: _filter,
      onSelect: (f) => setState(() => _filter = f),
      allCount: _allCount,
      collectedCount: _collectedCount,
    );

    final listContent = Column(
      children: [
        if (widget.groupedCoins != null && _serieKeys.length > 1)
          _SeriesTabs(
            keys: _serieKeys,
            selected: _selectedSerie ?? _serieKeys.first,
            onSelect: (k) => setState(() => _selectedSerie = k),
          ),
        Expanded(
          child: coins.isEmpty
              ? const _EmptyView()
              : ListView.builder(
                  key: PageStorageKey(
                    'coin_list_${widget.title}_${_selectedSerie ?? ''}',
                  ),
                  padding: EdgeInsets.only(
                    top: 8,
                    bottom: split != null ? 12 : 80,
                  ),
                  itemCount: coins.length,
                  itemBuilder: (context, i) {
                    final coin = coins[i];
                    final isSelected =
                        split != null && effectiveSelected?.id == coin.id;
                    return CoinListItem(
                      coin: coin,
                      selected: isSelected,
                      onTap: () {
                        if (split != null) {
                          setState(() => _selectedCoin = coin);
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => CoinDetailScreen(coin: coin),
                            ),
                          );
                        }
                      },
                    );
                  },
                ),
        ),
        if (split != null) SafeArea(top: false, child: bottomFilter),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          if (widget.isCommemorative)
            ExpressivePopupMenuButton<_CommemorativeCoinOrder>(
              tooltip: 'Ordenar monedas',
              initialValue: provider.commCoinsNewestFirst
                  ? _CommemorativeCoinOrder.newestFirst
                  : _CommemorativeCoinOrder.oldestFirst,
              onSelected: _setCommemorativeOrder,
              itemBuilder: (_) => [
                ExpressivePopupMenuItem(
                  value: _CommemorativeCoinOrder.oldestFirst,
                  icon: Icons.arrow_upward_rounded,
                  label: 'Más antiguas primero',
                  selected: !provider.commCoinsNewestFirst,
                ),
                ExpressivePopupMenuItem(
                  value: _CommemorativeCoinOrder.newestFirst,
                  icon: Icons.arrow_downward_rounded,
                  label: 'Más recientes primero',
                  selected: provider.commCoinsNewestFirst,
                ),
              ],
            ),
        ],
      ),
      body: split == null
          ? listContent
          : Row(
              children: [
                SizedBox(width: split.leftWidth, child: listContent),
                if (split.alignedToHinge)
                  SizedBox(width: split.gapWidth)
                else
                  VerticalDivider(
                    width: 1,
                    thickness: 1,
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                Expanded(
                  child: effectiveSelected == null
                      ? const _EmptyView()
                      : CoinDetailBody(
                          coin: effectiveSelected,
                          showInlineHeader: true,
                          onRelatedCoinTap: (relatedCoin) {
                            final inCurrentList =
                                coins.any((c) => c.id == relatedCoin.id);
                            if (inCurrentList) {
                              setState(() => _selectedCoin = relatedCoin);
                            } else {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) =>
                                      CoinDetailScreen(coin: relatedCoin),
                                ),
                              );
                            }
                          },
                        ),
                ),
              ],
            ),
      bottomNavigationBar: split == null ? bottomFilter : null,
    );
  }

  Future<void> _setCommemorativeOrder(
    _CommemorativeCoinOrder order,
  ) async {
    try {
      await context.read<AppProvider>().setCommCoinsNewestFirst(
          order == _CommemorativeCoinOrder.newestFirst);
    } catch (error) {
      debugPrint('Could not save commemorative coin order: $error');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No se pudo guardar el orden de monedas.')),
      );
    }
  }

  int get _allCount {
    if (widget.groupedCoins != null) {
      final key = _selectedSerie ?? _serieKeys.first;
      return widget.groupedCoins![key]?.length ?? 0;
    }
    return widget.coins!.length;
  }

  int get _collectedCount {
    final provider = context.read<AppProvider>();
    List<Coin> coins;
    if (widget.groupedCoins != null) {
      final key = _selectedSerie ?? _serieKeys.first;
      coins = widget.groupedCoins![key] ?? [];
    } else {
      coins = widget.coins!;
    }
    return provider.countCollected(coins);
  }
}

class _SeriesTabs extends StatelessWidget {
  final List<String> keys;
  final String selected;
  final ValueChanged<String> onSelect;

  const _SeriesTabs(
      {required this.keys, required this.selected, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      height: 44,
      color: colorScheme.surfaceContainerHighest,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        itemCount: keys.length,
        itemBuilder: (context, i) {
          final key = keys[i];
          final isSel = key == selected;
          return Padding(
            padding: const EdgeInsets.only(right: 6),
            child: FilterChip(
              label: Text(key),
              selected: isSel,
              onSelected: (_) => onSelect(key),
            ),
          );
        },
      ),
    );
  }
}

class _BottomFilter extends StatelessWidget {
  final CollectionFilter selected;
  final ValueChanged<CollectionFilter> onSelect;
  final int allCount;
  final int collectedCount;

  const _BottomFilter({
    required this.selected,
    required this.onSelect,
    required this.allCount,
    required this.collectedCount,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final missing = allCount - collectedCount;

    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 4,
            offset: const Offset(0, -2),
          )
        ],
      ),
      child: Row(
        children: [
          _FilterBtn(
            label: 'Todas ($allCount)',
            selected: selected == CollectionFilter.all,
            onTap: () => onSelect(CollectionFilter.all),
          ),
          _FilterBtn(
            label: 'Obtenidas ($collectedCount)',
            selected: selected == CollectionFilter.collected,
            onTap: () => onSelect(CollectionFilter.collected),
          ),
          _FilterBtn(
            label: 'Faltantes ($missing)',
            selected: selected == CollectionFilter.missing,
            onTap: () => onSelect(CollectionFilter.missing),
          ),
        ],
      ),
    );
  }
}

class _FilterBtn extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterBtn(
      {required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            border: selected
                ? Border(
                    top: BorderSide(color: colorScheme.primary, width: 2))
                : null,
          ),
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight:
                      selected ? FontWeight.bold : FontWeight.normal,
                  color: selected
                      ? colorScheme.primary
                      : colorScheme.onSurfaceVariant,
                ),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView();

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 48,
              color: colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            Text('No hay monedas en esta categoría',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                )),
          ],
        ),
      );
  }
}
