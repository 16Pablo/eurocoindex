import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/coin.dart';
import '../services/coins_service.dart';
import '../services/collection_service.dart';

enum LoadingState { idle, loading, loaded, error }

enum CollectionFilter { all, collected, missing }

class AppProvider extends ChangeNotifier {
  static const _commYearsNewestFirstKey = 'comm_years_newest_first';
  static const _commCoinsNewestFirstKey = 'comm_coins_newest_first';

  final CoinsService _coinsService = CoinsService();
  final CollectionService _collectionService = const CollectionService();

  LoadingState _state = LoadingState.idle;
  String _errorMessage = '';
  List<Coin> _allCoins = [];
  Set<int> _collectedIds = {};
  bool _commYearsNewestFirst = false;
  bool _commCoinsNewestFirst = false;

  LoadingState get state => _state;
  String get errorMessage => _errorMessage;
  List<Coin> get allCoins => _allCoins;
  Set<int> get collectedIds => _collectedIds;
  bool get isLoaded => _state == LoadingState.loaded;
  bool get commYearsNewestFirst => _commYearsNewestFirst;
  bool get commCoinsNewestFirst => _commCoinsNewestFirst;

  Future<void> setCommYearsNewestFirst(bool value) async {
    if (_commYearsNewestFirst == value) return;

    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_commYearsNewestFirstKey, value)) {
      throw StateError('Could not save the commemorative year order.');
    }
    _commYearsNewestFirst = value;
    notifyListeners();
  }

  Future<void> setCommCoinsNewestFirst(bool value) async {
    if (_commCoinsNewestFirst == value) return;

    final preferences = await SharedPreferences.getInstance();
    if (!await preferences.setBool(_commCoinsNewestFirstKey, value)) {
      throw StateError('Could not save the commemorative coin order.');
    }
    _commCoinsNewestFirst = value;
    notifyListeners();
  }

  // ── Listas filtradas ──────────────────────────────────────────────────────

  List<Coin> get normalCoins =>
      _allCoins.where((c) => !c.conm && c.emitida).toList();

  List<Coin> get commCoins =>
      _allCoins.where((c) => c.conm && c.emitida).toList();

  List<Coin> get nationalCommCoins =>
      _allCoins.where((c) => c.conm && !c.conj && c.emitida).toList();

  List<Coin> get jointCommCoins =>
      _allCoins.where((c) => c.conm && c.conj && c.emitida).toList();

  // ── Países ────────────────────────────────────────────────────────────────

  List<Map<String, String>> get normalCountries =>
      _uniqueCountries(normalCoins);

  List<Map<String, String>> get commCountries =>
      _uniqueCountries(nationalCommCoins);

  List<Map<String, String>> get jointCountries =>
      _uniqueCountries(jointCommCoins);

  List<Map<String, String>> _uniqueCountries(List<Coin> coins) {
    final seen = <String>{};
    final result = <Map<String, String>>[];
    for (final c in coins) {
      if (seen.add(c.idPais)) {
        result.add(
            {'idPais': c.idPais, 'paisES': c.paisES, 'flag': c.flag});
      }
    }
    result.sort((a, b) => a['paisES']!.compareTo(b['paisES']!));
    return result;
  }

  // ── Años de conmemorativas nacionales ─────────────────────────────────────

  List<int> get commYears {
    final years = <int>{};
    for (final c in nationalCommCoins) {
      years.add(c.anoInicio);
    }
    final sortedYears = years.toList()..sort();
    return _commYearsNewestFirst ? sortedYears.reversed.toList() : sortedYears;
  }

  // ── Series conjuntas (por IDserie + descr_serieES) ────────────────────────

  List<Map<String, String?>> get jointSeries {
    final seen = <String>{};
    final result = <Map<String, String?>>[];
    for (final c in jointCommCoins) {
      final key = c.idSerie ?? '';
      if (key.isNotEmpty && seen.add(key)) {
        result.add({
          'id': key,
          'titulo': c.descrSerieES,
          'image': c.imageCoin,
        });
      }
    }
    return result;
  }

  // ── Filtros de monedas ────────────────────────────────────────────────────

  Map<String, List<Coin>> normalCoinsByCountry(String idPais) =>
      _groupBySerie(normalCoins.where((c) => c.idPais == idPais).toList());

  List<Coin> normalCoinsByValue(int valor) {
    return normalCoins.where((c) => c.valor == valor).toList()
      ..sort((a, b) {
        final pc = a.paisES.compareTo(b.paisES);
        return pc != 0 ? pc : a.anoInicio.compareTo(b.anoInicio);
      });
  }

  Map<String, List<Coin>> commCoinsByCountry(String idPais) {
    final coins = nationalCommCoins
        .where((c) => c.idPais == idPais)
        .toList()
      ..sort((a, b) => a.anoInicio.compareTo(b.anoInicio));
    return _groupBySerie(coins);
  }

  List<Coin> commCoinsByYear(int year) {
    return nationalCommCoins
        .where((c) => c.anoInicio == year)
        .toList()
      ..sort((a, b) => a.paisES.compareTo(b.paisES));
  }

  List<Coin> jointCoinsByCountry(String idPais) {
    return jointCommCoins
        .where((c) => c.idPais == idPais)
        .toList()
      ..sort((a, b) => a.anoInicio.compareTo(b.anoInicio));
  }

  List<Coin> jointCoinsBySeries(String idSerie) {
    return jointCommCoins
        .where((c) => (c.idSerie ?? '') == idSerie)
        .toList()
      ..sort((a, b) => a.paisES.compareTo(b.paisES));
  }

  Map<String, List<Coin>> _groupBySerie(List<Coin> coins) {
    final Map<String, List<Coin>> grouped = {};
    for (final c in coins) {
      final key = c.descrSerieES ?? 'Sin serie';
      grouped.putIfAbsent(key, () => []).add(c);
    }
    return grouped;
  }

  // ── Búsqueda ──────────────────────────────────────────────────────────────

  Future<List<Coin>> search({
    int? valor,
    String? idPais,
    int? year,
    String? tag,
    String? text,
  }) {
    return compute(
      _searchCoins,
      _CoinSearchRequest(
        coins: _allCoins,
        valor: valor,
        idPais: idPais,
        year: year,
        tag: tag,
        query: text == null ? null : _normalizeSearchText(text.trim()),
      ),
      debugLabel: 'search coins',
    );
  }

  List<String> get allTags {
    final tags = <String>{};
    for (final c in _allCoins) {
      if (c.tagES != null) {
        tags.add(c.tagES!);
      }
      if (c.subtagES != null) {
        tags.add(c.subtagES!);
      }
      if (c.coincidencia != null) {
        tags.add(c.coincidencia!);
      }
    }
    return tags.toList()..sort();
  }

  // ── Colección ─────────────────────────────────────────────────────────────

  bool isCollected(int coinId) => _collectedIds.contains(coinId);

  Future<void> toggleCollection(int coinId) async {
    final wasAdded =
        await _collectionService.toggleCoin(coinId, _collectedIds);
    if (wasAdded) {
      _collectedIds = {..._collectedIds, coinId};
    } else {
      _collectedIds =
          _collectedIds.where((id) => id != coinId).toSet();
    }
    notifyListeners();
  }

  List<Coin> applyFilter(List<Coin> coins, CollectionFilter filter) {
    switch (filter) {
      case CollectionFilter.all:
        return coins;
      case CollectionFilter.collected:
        return coins.where((c) => _collectedIds.contains(c.id)).toList();
      case CollectionFilter.missing:
        return coins.where((c) => !_collectedIds.contains(c.id)).toList();
    }
  }

  int countCollected(List<Coin> coins) =>
      coins.where((c) => _collectedIds.contains(c.id)).length;

  // ── Carga ─────────────────────────────────────────────────────────────────

  Future<void> loadData({bool clearImageCache = false}) async {
    if (_state == LoadingState.loading) {
      return;
    }
    _state = LoadingState.loading;
    _errorMessage = '';
    notifyListeners();

    try {
      final results = await Future.wait([
        _coinsService.loadCoins(forceRefresh: clearImageCache),
        _collectionService.getCollectedIds(),
      ]);
      _allCoins = results[0] as List<Coin>;
      _collectedIds = results[1] as Set<int>;
      await _loadSortPreferences();
      _state = LoadingState.loaded;
    } catch (e) {
      final raw = e.toString();
      _errorMessage = raw.startsWith('Exception: ') ? raw.substring(11) : raw;
      _state = LoadingState.error;
    }
    notifyListeners();
  }

  Future<void> _loadSortPreferences() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      _commYearsNewestFirst =
          preferences.getBool(_commYearsNewestFirstKey) ?? false;
      _commCoinsNewestFirst =
          preferences.getBool(_commCoinsNewestFirstKey) ?? false;
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'display preferences',
          context: ErrorDescription('while loading coin sorting preferences'),
        ),
      );
    }
  }

  // ── Exportar / Importar ───────────────────────────────────────────────────

  Future<File> exportCollection() => _collectionService.exportCollection();

  Future<int> importCollection(File file) async {
    final count = await _collectionService.importCollection(file);
    _collectedIds = await _collectionService.getCollectedIds();
    notifyListeners();
    return count;
  }

  Future<DateTime?> getLastUpdate() => _coinsService.getLastUpdate();

  Future<bool> checkForRemoteUpdate() => _coinsService.hasRemoteUpdate();

  Future<bool> getCheckUpdatesOnStart() =>
      _coinsService.getCheckUpdatesOnStartPref();

  Future<void> setCheckUpdatesOnStart(bool value) =>
      _coinsService.setCheckUpdatesOnStartPref(value);
}

class _CoinSearchRequest {
  final List<Coin> coins;
  final int? valor;
  final String? idPais;
  final int? year;
  final String? tag;
  final String? query;

  const _CoinSearchRequest({
    required this.coins,
    required this.valor,
    required this.idPais,
    required this.year,
    required this.tag,
    required this.query,
  });
}

List<Coin> _searchCoins(_CoinSearchRequest request) {
  return request.coins.where((c) {
    if (!c.emitida) return false;
    if (request.valor != null && c.valor != request.valor) return false;
    if (request.idPais != null && c.idPais != request.idPais) return false;
    if (request.year != null && !c.issuedInYear(request.year!)) return false;
    if (request.tag != null &&
        c.tagES != request.tag &&
        c.subtagES != request.tag &&
        c.coincidencia != request.tag) {
      return false;
    }
    final query = request.query;
    if (query != null &&
        query.isNotEmpty &&
        ![
          c.titulo,
          c.descrCoinES,
          c.motivoES,
          c.tagES,
          c.paisES,
          c.paisVO,
        ]
            .whereType<String>()
            .any((value) => _normalizeSearchText(value).contains(query))) {
      return false;
    }
    return true;
  }).toList()
    ..sort((a, b) {
      final valorCmp = b.valor.compareTo(a.valor);
      if (valorCmp != 0) return valorCmp;
      final anoCmp = a.anoInicio.compareTo(b.anoInicio);
      if (anoCmp != 0) return anoCmp;
      final dateCmp = a.sortKey.compareTo(b.sortKey);
      if (dateCmp != 0) return dateCmp;
      final titleA = a.titulo ?? a.descrSerieES ?? '';
      final titleB = b.titulo ?? b.descrSerieES ?? '';
      return titleA.compareTo(titleB);
    });
}

const _searchCharacterGroups = {
  'a': 'áàâãäåāăą',
  'c': 'çćĉċč',
  'd': 'ďđ',
  'e': 'éèêëēĕėęě',
  'g': 'ĝğġģ',
  'h': 'ĥħ',
  'i': 'íìîïĩīĭįı',
  'j': 'ĵ',
  'k': 'ķ',
  'l': 'ĺļľŀł',
  'n': 'ñńņň',
  'o': 'óòôõöōŏőø',
  'r': 'ŕŗř',
  's': 'śŝşš',
  't': 'ţťŧ',
  'u': 'úùûüũūŭůűų',
  'w': 'ŵ',
  'y': 'ýÿŷ',
  'z': 'źżž',
  'α': 'ά',
  'ε': 'έ',
  'η': 'ή',
  'ι': 'ίϊΐ',
  'ο': 'ό',
  'σ': 'ς',
  'υ': 'ύϋΰ',
  'ω': 'ώ',
  'е': 'ё',
};

final _searchCharacterReplacements = {
  for (final group in _searchCharacterGroups.entries)
    for (final rune in group.value.runes)
      String.fromCharCode(rune): group.key,
};

String _normalizeSearchText(String value) {
  final normalized = StringBuffer();
  for (final rune in value.toLowerCase().runes) {
    if (rune >= 0x0300 && rune <= 0x036f) continue;
    final character = String.fromCharCode(rune);
    normalized.write(_searchCharacterReplacements[character] ?? character);
  }
  return normalized.toString();
}
