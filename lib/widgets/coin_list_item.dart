import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/coin.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/coin_image.dart';

class CoinListItem extends StatelessWidget {
  final Coin coin;
  final VoidCallback? onTap;
  final bool selected;

  const CoinListItem({
    super.key,
    required this.coin,
    this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final collected = provider.isCollected(coin.id);
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      color: selected
          ? colorScheme.secondaryContainer.withValues(alpha: 0.45)
          : null,
      shape: selected
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppTheme.cardRadius),
              side: BorderSide(color: colorScheme.primary, width: 1.5),
            )
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.cardRadius),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            children: [
              // Imagen moneda
              CoinImage(
                filename: coin.imageCoin,
                type: CoinImageType.coin,
                width: 76,
                height: 76,
                borderRadius: BorderRadius.circular(AppTheme.imageRadius),
              ),
              const SizedBox(width: 12),
              // Información
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Valor
                    Text(
                      coin.valorLabel,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    // Título o serie
                    Text(
                      coin.conm
                          ? (coin.titulo ?? coin.descrSerieES ?? '')
                          : (coin.descrSerieES ?? ''),
                      style: textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    // Descripción de la moneda
                    if (coin.descrCoinES != null &&
                        coin.descrCoinES!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        coin.descrCoinES!,
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.3,
                        ),
                      ),
                    ],
                    const SizedBox(height: 2),
                    // País en idioma original
                    if (coin.paisVO.isNotEmpty)
                      Text(
                        coin.paisVO,
                        style: textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    // Año(s)
                    Text(
                      coin.yearRange,
                      style: textTheme.labelSmall?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              // Botón colección
              GestureDetector(
                onTap: () => provider.toggleCollection(coin.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: collected
                        ? colorScheme.primary
                        : colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    collected ? Icons.check : Icons.add,
                    color: collected
                        ? colorScheme.onPrimary
                        : colorScheme.onSurfaceVariant,
                    size: 18,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
