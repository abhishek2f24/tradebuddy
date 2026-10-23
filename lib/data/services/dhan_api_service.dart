import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:tradebuddy/data/services/csv_parser_service.dart';
import 'package:tradebuddy/data/services/dhan_auth_service.dart';

class DhanApiService {
  static const _base = 'https://api.dhan.co';

  static Future<Map<String, String>> _authHeaders() async {
    final token = await DhanAuthService.getAccessToken();
    final clientId = await DhanAuthService.getClientId();
    return {
      'access-token': token ?? '',
      'client-id': clientId ?? '',
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
  }

  static void _assertOk(http.Response r) {
    if (r.statusCode == 401 || r.statusCode == 403) {
      throw Exception(
        'Dhan session expired. Please reconnect your account.',
      );
    }
    if (r.statusCode != 200) {
      throw Exception(
        'Dhan API error (${r.statusCode}). Check your internet and try again.',
      );
    }
  }

  // ── Fetch today's squared-off positions ───────────────────────────────────

  static Future<List<ParsedTrade>> fetchTodayTrades() async {
    final headers = await _authHeaders();
    final response = await http
        .get(Uri.parse('$_base/v2/positions'), headers: headers)
        .timeout(const Duration(seconds: 20));

    _assertOk(response);

    final body = json.decode(response.body);
    final List raw = body is List
        ? body
        : (body is Map && body['data'] is List ? body['data'] as List : []);

    return _parsePositions(raw, DateTime.now());
  }

  // ── Fetch trades from tradebook for a specific past date ──────────────────

  static Future<List<ParsedTrade>> fetchTradesForDate(DateTime date) async {
    final dateStr =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';

    final headers = await _authHeaders();
    final response = await http
        .get(
          Uri.parse('$_base/v2/tradebook/$dateStr/$dateStr'),
          headers: headers,
        )
        .timeout(const Duration(seconds: 20));

    _assertOk(response);

    final body = json.decode(response.body);
    final List raw = body is List
        ? body
        : (body is Map && body['data'] is List ? body['data'] as List : []);

    return _parseTradebook(raw, date);
  }

  // ── Positions parser (today — already has buyAvg/sellAvg) ─────────────────

  static List<ParsedTrade> _parsePositions(List raw, DateTime date) {
    final trades = <ParsedTrade>[];

    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;

      // Only squared-off (fully closed) intraday positions
      final posType = item['positionType']?.toString() ?? '';
      if (posType != 'CLOSED') continue;

      final buyQty = _num(item['buyQty'] ?? item['dayBuyQty'] ?? 0);
      final sellQty = _num(item['sellQty'] ?? item['daySellQty'] ?? 0);
      final buyAvg = _num(item['buyAvg'] ?? 0);
      final sellAvg = _num(item['sellAvg'] ?? 0);

      if (buyQty <= 0 || sellQty <= 0 || buyAvg <= 0 || sellAvg <= 0) continue;

      final symbol = item['tradingSymbol']?.toString().trim() ?? '';
      if (symbol.isEmpty) continue;

      trades.add(ParsedTrade(
        symbol: symbol.toUpperCase(),
        tradeType: _inferType(
          symbol,
          item['productType']?.toString() ?? 'INTRADAY',
          item['drvOptionType']?.toString() ?? 'NA',
        ),
        entryPrice: double.parse(buyAvg.toStringAsFixed(2)),
        exitPrice: double.parse(sellAvg.toStringAsFixed(2)),
        quantity: buyQty,
        entryTime: DateTime(date.year, date.month, date.day, 9, 15),
        exitTime: DateTime(date.year, date.month, date.day, 15, 30),
      ));
    }

    return trades;
  }

  // ── Tradebook parser (historical — raw order fills, need pairing) ─────────

  static List<ParsedTrade> _parseTradebook(List raw, DateTime date) {
    // Group fills by (symbol, productType)
    final groups = <String, _FillGroup>{};

    for (final item in raw) {
      if (item is! Map<String, dynamic>) continue;

      final symbol = item['tradingSymbol']?.toString().trim() ?? '';
      final productType = item['productType']?.toString() ?? 'INTRADAY';
      final txType = item['transactionType']?.toString().toUpperCase() ?? '';
      final qty = _num(item['tradedQuantity'] ?? 0);
      final price = _num(item['tradedPrice'] ?? 0);

      if (symbol.isEmpty || qty <= 0 || price <= 0) continue;

      final key = '${symbol}_$productType';
      final group = groups.putIfAbsent(
        key,
        () => _FillGroup(
          symbol: symbol,
          productType: productType,
          optionType: item['drvOptionType']?.toString() ?? 'NA',
        ),
      );

      if (txType == 'BUY') {
        group.buyQty += qty;
        group.buyValue += qty * price;
      } else if (txType == 'SELL') {
        group.sellQty += qty;
        group.sellValue += qty * price;
      }
    }

    final trades = <ParsedTrade>[];
    for (final g in groups.values) {
      if (g.buyQty <= 0 || g.sellQty <= 0) continue;
      final qty = g.buyQty < g.sellQty ? g.buyQty : g.sellQty;
      final buyAvg = g.buyValue / g.buyQty;
      final sellAvg = g.sellValue / g.sellQty;
      if (buyAvg <= 0 || sellAvg <= 0) continue;

      trades.add(ParsedTrade(
        symbol: g.symbol.toUpperCase(),
        tradeType: _inferType(g.symbol, g.productType, g.optionType),
        entryPrice: double.parse(buyAvg.toStringAsFixed(2)),
        exitPrice: double.parse(sellAvg.toStringAsFixed(2)),
        quantity: qty,
        entryTime: DateTime(date.year, date.month, date.day, 9, 15),
        exitTime: DateTime(date.year, date.month, date.day, 15, 30),
      ));
    }
    return trades;
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  static String _inferType(String symbol, String productType, String optionType) {
    final sym = symbol.toUpperCase();
    if (optionType == 'PUT' || RegExp(r'\d+PE$').hasMatch(sym)) return 'Options Sell';
    if (optionType == 'CALL' || RegExp(r'\d+CE$').hasMatch(sym)) return 'Options Buy';
    if (sym.contains('FUT') || productType == 'MARGIN' || productType == 'MTF') {
      return 'Futures';
    }
    if (productType == 'CNC' || productType == 'NRML') return 'Swing';
    return 'Scalp';
  }

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v.replaceAll(',', '')) ?? 0;
    return 0;
  }
}

class _FillGroup {
  final String symbol;
  final String productType;
  final String optionType;
  double buyQty = 0;
  double buyValue = 0;
  double sellQty = 0;
  double sellValue = 0;

  _FillGroup({
    required this.symbol,
    required this.productType,
    required this.optionType,
  });
}
