import 'dart:convert';
import 'dart:math';
import 'package:http/http.dart' as http;
import 'package:tradebuddy/data/services/csv_parser_service.dart';

enum BrokerType { dhan, zerodha, angelOne, unknown }

class SnapshotResult {
  final String? traderName;
  final DateTime date;
  final double totalPnl;
  final List<ParsedTrade> trades;
  final BrokerType broker;

  const SnapshotResult({
    this.traderName,
    required this.date,
    required this.totalPnl,
    required this.trades,
    required this.broker,
  });
}

class BrokerSnapshotService {
  static const _headers = {
    'User-Agent':
        'Mozilla/5.0 (Linux; Android 12; SM-G991B) AppleWebKit/537.36 '
        '(KHTML, like Gecko) Chrome/112.0.0.0 Mobile Safari/537.36',
    'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
    'Accept-Language': 'en-IN,en;q=0.9',
  };

  // ── JS injected into WebView after page renders ───────────────────────────────

  static const extractJs = r"""
(function() {
  try {
    // 1. Next.js SSR data
    if (window.__NEXT_DATA__) {
      return JSON.stringify({t:'n', d: window.__NEXT_DATA__});
    }

    // 2. Scan window globals for trade/P&L data objects
    try {
      var keys = Object.keys(window);
      for (var i = 0; i < keys.length; i++) {
        var k = keys[i];
        if (k.length < 2 || k.startsWith('webkit') || k.startsWith('on')) continue;
        try {
          var v = window[k];
          if (v && typeof v === 'object' && !Array.isArray(v)) {
            var s = JSON.stringify(v);
            if (s && s.length > 100 && s.length < 300000 &&
                (s.indexOf('pnl') > -1 || s.indexOf('PnL') > -1 ||
                 s.indexOf('trade') > -1 || s.indexOf('position') > -1 ||
                 s.indexOf('profit') > -1 || s.indexOf('symbol') > -1)) {
              return JSON.stringify({t:'global', d: v});
            }
          }
        } catch(e2) {}
      }
    } catch(e3) {}

    // 3. Tables
    var tables = [];
    document.querySelectorAll('table').forEach(function(t) {
      var rows = [];
      t.querySelectorAll('tr').forEach(function(r) {
        var cells = Array.from(r.querySelectorAll('td,th'))
          .map(function(c) { return c.innerText.replace(/\s+/g,' ').trim(); })
          .filter(Boolean);
        if (cells.length) rows.push(cells);
      });
      if (rows.length > 1) tables.push(rows);
    });
    if (tables.length) {
      return JSON.stringify({t:'tables', tables: tables, body: document.body.innerText});
    }

    // 4. All rendered text lines (universal SPA fallback)
    var lines = document.body.innerText.split('\n')
      .map(function(l){ return l.trim(); }).filter(Boolean);
    return JSON.stringify({t:'lines', lines: lines, title: document.title});
  } catch(e) {
    return JSON.stringify({t:'err', msg: e.message});
  }
})()
""";

  // ── Broker detection ──────────────────────────────────────────────────────────

  static BrokerType detectBroker(String url) {
    final host = Uri.tryParse(url)?.host.toLowerCase() ?? '';
    if (host.contains('dhan.co')) { return BrokerType.dhan; }
    if (host.contains('sensibull.com') ||
        host.contains('zerodha.com') ||
        host.contains('kite.trade')) { return BrokerType.zerodha; }
    if (host.contains('angelone.in') || host.contains('angelbroking.com')) {
      return BrokerType.angelOne;
    }
    return BrokerType.unknown;
  }

  static bool isSensibull(String url) =>
      Uri.tryParse(url)?.host.toLowerCase().contains('sensibull.com') ?? false;

  // ── HTTP fast path (SSR pages) ────────────────────────────────────────────────

  static Future<SnapshotResult> parseFromHttp(String url) async {
    final broker = _assertSupported(url);
    final http.Response response;
    try {
      response = await http
          .get(Uri.parse(url), headers: _headers)
          .timeout(const Duration(seconds: 15));
    } catch (_) {
      throw Exception('Could not fetch snapshot. Check your internet connection.');
    }
    if (response.statusCode != 200) {
      throw Exception(
        'Could not fetch snapshot (HTTP ${response.statusCode}). Check the link is still valid.',
      );
    }
    return _parseHtml(response.body, broker);
  }

  // ── WebView path (CSR pages — main entry point) ───────────────────────────────

  static SnapshotResult parseFromWebViewMap(Map<String, dynamic> data, String url) {
    final broker = _assertSupported(url);
    final type = data['t'] as String? ?? '';

    List<String> bodyLines() {
      final body = data['body']?.toString() ?? '';
      final list = (data['lines'] as List?)?.map((l) => l.toString()).toList();
      if (list != null && list.isNotEmpty) return list;
      if (body.isNotEmpty) return body.split('\n');
      return [];
    }

    switch (type) {
      case 'n':
        final r = _fromNextData(data['d'], broker);
        if (r != null && r.trades.isNotEmpty) return r;
        break;

      case 'global':
        final r = _fromGlobalState(data['d'], broker);
        if (r != null && r.trades.isNotEmpty) return r;
        final r2 = _fromLines(bodyLines(), null, broker);
        if (r2 != null && r2.trades.isNotEmpty) return r2;
        break;

      case 'tables':
        final rawTables = data['tables'] as List?;
        if (rawTables != null) {
          final tables = rawTables
              .map((r) => (r as List).map((c) => c.toString()).toList())
              .toList();
          final r = _fromTableRows(tables, data['body']?.toString() ?? '', broker);
          if (r != null && r.trades.isNotEmpty) return r;
        }
        final r2 = _fromLines(bodyLines(), null, broker);
        if (r2 != null && r2.trades.isNotEmpty) return r2;
        break;

      case 'lines':
        final r = _fromLines(bodyLines(), null, broker);
        if (r != null && r.trades.isNotEmpty) return r;
        break;
    }

    final brokerLabel = broker == BrokerType.dhan ? 'Dhan' : 'Sensibull/Zerodha';
    throw Exception(
      'Could not extract trades from this $brokerLabel snapshot.\n'
      'The page may still be loading — try again, or use CSV import.',
    );
  }

  // ── HTML parser (SSR fallback) ────────────────────────────────────────────────

  static SnapshotResult _parseHtml(String html, BrokerType broker) {
    final nextMatch = RegExp(
      r'<script[^>]*id="__NEXT_DATA__"[^>]*>([\s\S]*?)</script>',
    ).firstMatch(html);

    if (nextMatch != null) {
      try {
        final r = _fromNextData(json.decode(nextMatch.group(1)!), broker);
        if (r != null && r.trades.isNotEmpty) return r;
      } catch (_) {}
    }

    final tagRe = RegExp(r'<[^>]+>');
    final tableRows = <List<String>>[];
    for (final rowMatch in RegExp(
      r'<tr[^>]*>([\s\S]*?)</tr>',
      caseSensitive: false,
    ).allMatches(html)) {
      final cells = RegExp(r'<td[^>]*>([\s\S]*?)</td>', caseSensitive: false)
          .allMatches(rowMatch.group(1)!)
          .map((m) => m.group(1)!
              .replaceAll(tagRe, '')
              .replaceAll('&nbsp;', ' ')
              .trim())
          .where((c) => c.isNotEmpty)
          .toList();
      if (cells.isNotEmpty) tableRows.add(cells);
    }

    if (tableRows.isNotEmpty) {
      final r = _fromTableRows(tableRows, html, broker);
      if (r != null && r.trades.isNotEmpty) return r;
    }

    throw Exception('The page requires a browser to load. Use the link import option.');
  }

  // ── __NEXT_DATA__ parser ──────────────────────────────────────────────────────

  static SnapshotResult? _fromNextData(dynamic data, BrokerType broker) {
    if (data is! Map<String, dynamic>) return null;
    final pageProps = _dig(data, ['props', 'pageProps']);
    if (pageProps == null) return null;

    final traderName = _findStr(pageProps, [
      'name', 'clientName', 'userName', 'dhanClientName',
      'clientName', 'verifiedName',
    ]);
    final dateStr = _findStr(pageProps, [
      'date', 'tradeDate', 'reportDate', 'snapshotDate', 'pnlDate',
    ]);
    final date = dateStr != null ? (_tryDate(dateStr) ?? DateTime.now()) : DateTime.now();

    List<dynamic>? rawList;
    for (final key in [
      'positions', 'closedPositions', 'trades', 'pnlData',
      'data', 'closedList', 'tradeList', 'pnlList',
    ]) {
      final val = _dig(pageProps, [key]);
      if (val is List && val.isNotEmpty) { rawList = val; break; }
    }

    if (rawList == null && pageProps is Map<String, dynamic>) {
      for (final v in pageProps.values) {
        if (v is Map<String, dynamic>) {
          for (final key in ['positions', 'closedPositions', 'trades', 'data']) {
            final val = v[key];
            if (val is List && val.isNotEmpty) { rawList = val; break; }
          }
          if (rawList != null) break;
        }
      }
    }

    if (rawList == null) return null;
    return _fromJsonList(rawList, traderName, date, broker);
  }

  // ── Global window state parser ────────────────────────────────────────────────

  static SnapshotResult? _fromGlobalState(dynamic data, BrokerType broker) {
    if (data is! Map<String, dynamic>) return null;

    // Walk one level deep looking for trade lists
    List<dynamic>? rawList;
    for (final key in [
      'trades', 'positions', 'closedPositions', 'pnl',
      'data', 'tradeList', 'pnlList', 'results',
    ]) {
      final val = data[key];
      if (val is List && val.isNotEmpty) { rawList = val; break; }
    }

    if (rawList == null) {
      for (final v in data.values) {
        if (v is List && v.isNotEmpty && v.first is Map) { rawList = v; break; }
        if (v is Map<String, dynamic>) {
          for (final key in ['trades', 'positions', 'data']) {
            final val = v[key];
            if (val is List && val.isNotEmpty) { rawList = val; break; }
          }
          if (rawList != null) break;
        }
      }
    }

    if (rawList == null) return null;

    final dateStr = _findStr(data, ['date', 'tradeDate', 'reportDate', 'pnlDate']);
    final date = dateStr != null ? (_tryDate(dateStr) ?? DateTime.now()) : DateTime.now();
    final name = _findStr(data, ['name', 'clientName', 'userName', 'verifiedName']);

    return _fromJsonList(rawList, name, date, broker);
  }

  // ── JSON list → ParsedTrade ───────────────────────────────────────────────────

  static SnapshotResult? _fromJsonList(
    List<dynamic> list,
    String? traderName,
    DateTime date,
    BrokerType broker,
  ) {
    final trades = <ParsedTrade>[];
    double totalPnl = 0;

    for (final item in list) {
      if (item is! Map<String, dynamic>) continue;
      try {
        final symbol = (item['tradingSymbol'] ?? item['symbol'] ?? item['name'] ??
                item['securityId'] ?? item['instrumentName'] ??
                item['instrument'] ?? item['scrip'] ?? '')
            .toString().trim();
        if (symbol.isEmpty || _isHeader(symbol)) continue;

        final orderType = (item['orderType'] ?? item['productType'] ?? item['type'] ??
                item['tradeType'] ?? item['product'] ?? 'INTRADAY')
            .toString();

        final qty = _num(item['quantity'] ?? item['qty'] ?? item['lotSize'] ??
            item['lots'] ?? item['buyQty'] ?? 0);
        final avgBuy = _num(item['avgBuyPrice'] ?? item['buyAvg'] ??
            item['averageBuyPrice'] ?? item['buyPrice'] ??
            item['avgCostPrice'] ?? item['entryPrice'] ?? 0);
        final avgSell = _num(item['avgSellPrice'] ?? item['sellAvg'] ??
            item['averageSellPrice'] ?? item['sellPrice'] ??
            item['exitPrice'] ?? 0);

        if (qty <= 0 || avgBuy <= 0 || avgSell <= 0) continue;

        trades.add(ParsedTrade(
          symbol: symbol.toUpperCase(),
          tradeType: _inferType(symbol, orderType),
          entryPrice: double.parse(avgBuy.toStringAsFixed(2)),
          exitPrice: double.parse(avgSell.toStringAsFixed(2)),
          quantity: qty,
          entryTime: DateTime(date.year, date.month, date.day, 9, 15),
          exitTime: DateTime(date.year, date.month, date.day, 15, 30),
        ));
        totalPnl += (avgSell - avgBuy) * qty;
      } catch (_) { continue; }
    }

    if (trades.isEmpty) return null;
    return SnapshotResult(
      traderName: traderName,
      date: date,
      totalPnl: totalPnl,
      trades: trades,
      broker: broker,
    );
  }

  // ── Table rows parser ─────────────────────────────────────────────────────────

  static SnapshotResult? _fromTableRows(
      List<List<String>> rows, String bodyText, BrokerType broker) {
    final date = _extractDate(bodyText) ?? DateTime.now();
    final trades = <ParsedTrade>[];
    double totalPnl = 0;

    for (final cells in rows) {
      if (cells.length < 4) continue;
      final symbol = cells[0];
      if (_isHeader(symbol) || !RegExp(r'[A-Za-z]').hasMatch(symbol)) continue;

      final orderType = cells.length > 1 ? cells[1] : 'INTRADAY';

      int numIdx = 0;
      double qty = 0, avgBuy = 0, avgSell = 0;
      for (int i = 1; i < cells.length && numIdx < 3; i++) {
        final n = double.tryParse(
          cells[i].replaceAll(',', '').replaceAll('₹', '').trim(),
        );
        if (n != null && n > 0) {
          if (numIdx == 0) { qty = n; }
          else if (numIdx == 1) { avgBuy = n; }
          else { avgSell = n; }
          numIdx++;
        }
      }

      if (qty <= 0 || avgBuy <= 0 || avgSell <= 0) continue;

      trades.add(ParsedTrade(
        symbol: symbol.toUpperCase(),
        tradeType: _inferType(symbol, orderType),
        entryPrice: double.parse(avgBuy.toStringAsFixed(2)),
        exitPrice: double.parse(avgSell.toStringAsFixed(2)),
        quantity: qty,
        entryTime: DateTime(date.year, date.month, date.day, 9, 15),
        exitTime: DateTime(date.year, date.month, date.day, 15, 30),
      ));
      totalPnl += (avgSell - avgBuy) * qty;
    }

    if (trades.isEmpty) return null;
    return SnapshotResult(
      date: date,
      totalPnl: totalPnl,
      trades: trades,
      broker: broker,
    );
  }

  // ── Body text / lines parser (universal SPA fallback) ────────────────────────

  static SnapshotResult? _fromLines(
      List<String> lines, String? traderName, BrokerType broker) {
    final clean = lines.map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    final date = _extractDate(clean.join('\n')) ?? DateTime.now();

    // Matches Indian exchange instrument names
    final instrumentRe = RegExp(
      r'^(?:NIFTY|BANKNIFTY|SENSEX|FINNIFTY|MIDCPNIFTY|[A-Z]{2,15})'
      r'(?:\s+\d{1,2}\s+[A-Z]{3})?'
      r'(?:\s+\d{2,6})?'
      r'(?:\s+(?:CE|PE|FUT|CALL|PUT|FUTURES))?$',
      caseSensitive: false,
    );
    final numRe = RegExp(r'[\d,]+\.?\d*');

    String? foundName;
    final trades = <ParsedTrade>[];
    double totalPnl = 0;

    for (int i = 0; i < clean.length; i++) {
      final line = clean[i];

      // First title-case line with no digits → trader name
      if (foundName == null && line.length > 2 && line.length < 60 &&
          RegExp(r'^[A-Z][a-z]').hasMatch(line) &&
          !RegExp(r'\d').hasMatch(line)) {
        foundName = line;
        continue;
      }

      if (line.length < 3 || line.length > 80) continue;
      if (!instrumentRe.hasMatch(line)) continue;
      if (_isHeader(line)) continue;

      final symbol = line.toUpperCase();
      final ctx = clean.sublist(i + 1, min(i + 9, clean.length));
      final ctxStr = ctx.join(' ');

      // Order type
      String orderType = 'INTRADAY';
      for (final c in ctx) {
        final cl = c.toLowerCase();
        if (cl.contains('intraday') || cl == 'mis') { orderType = 'INTRADAY'; break; }
        if (cl.contains('normal') || cl == 'cnc' || cl == 'nrml') { orderType = 'NORMAL'; break; }
      }

      // Lot count
      double qty = 1;
      final lotM = RegExp(r'(\d+)\s*[Ll]ot', caseSensitive: false).firstMatch(ctxStr);
      if (lotM != null) qty = double.parse(lotM.group(1)!);

      // Price numbers
      final prices = numRe
          .allMatches(ctxStr)
          .map((m) => double.tryParse(m.group(0)!.replaceAll(',', '')))
          .where((n) => n != null && n > 1)
          .cast<double>()
          .toList();

      if (prices.length < 2) continue;

      // If no lot match and first number is small, treat it as qty
      if (lotM == null && prices[0] < 10000 && prices.length >= 3) {
        qty = prices[0];
        prices.removeAt(0);
      }

      final avgBuy = prices[0];
      final avgSell = prices[1];
      if (avgBuy <= 0 || avgSell <= 0 || avgBuy == avgSell) continue;

      trades.add(ParsedTrade(
        symbol: symbol,
        tradeType: _inferType(symbol, orderType),
        entryPrice: double.parse(avgBuy.toStringAsFixed(2)),
        exitPrice: double.parse(avgSell.toStringAsFixed(2)),
        quantity: qty,
        entryTime: DateTime(date.year, date.month, date.day, 9, 15),
        exitTime: DateTime(date.year, date.month, date.day, 15, 30),
      ));
      totalPnl += (avgSell - avgBuy) * qty;
    }

    if (trades.isEmpty) return null;
    return SnapshotResult(
      traderName: traderName ?? foundName,
      date: date,
      totalPnl: totalPnl,
      trades: trades,
      broker: broker,
    );
  }

  // ── Helpers ───────────────────────────────────────────────────────────────────

  static BrokerType _assertSupported(String url) {
    final broker = detectBroker(url);
    if (broker == BrokerType.unknown) {
      throw Exception(
        'Unsupported broker URL.\nSupported: Dhan (get.dhan.co) and Zerodha via Sensibull (web.sensibull.com).',
      );
    }
    if (broker == BrokerType.angelOne) {
      throw Exception('Angel One support is coming soon.');
    }
    return broker;
  }

  static String _inferType(String symbol, String orderType) {
    final sym = symbol.toUpperCase();
    final order = orderType.toUpperCase();
    if (sym.contains(' PE') || sym.contains(' PUT') || RegExp(r'\d+PE$').hasMatch(sym)) {
      return 'Options Sell';
    }
    if (sym.contains(' CE') || sym.contains(' CALL') || RegExp(r'\d+CE$').hasMatch(sym)) {
      return 'Options Buy';
    }
    if (sym.contains('FUT') || sym.contains('FUTURE') || order.contains('FUT')) {
      return 'Futures';
    }
    if (order.contains('INTRADAY') || order == 'MIS' || order == 'BO' || order == 'CO') {
      return 'Scalp';
    }
    if (order.contains('NORMAL') || order == 'CNC' || order == 'NRML') return 'Swing';
    return 'Scalp';
  }

  static bool _isHeader(String text) {
    const headers = {'symbol', 'name', 'instrument', 'security', 'scrip', 'type', 'loading...'};
    return headers.contains(text.toLowerCase().trim());
  }

  static dynamic _dig(dynamic obj, List<String> keys) {
    dynamic cur = obj;
    for (final k in keys) {
      cur = cur is Map<String, dynamic> ? cur[k] : null;
      if (cur == null) return null;
    }
    return cur;
  }

  static String? _findStr(dynamic obj, List<String> keys) {
    if (obj is! Map<String, dynamic>) return null;
    for (final k in keys) {
      final v = obj[k];
      if (v is String && v.isNotEmpty) return v;
    }
    return null;
  }

  static double _num(dynamic v) {
    if (v is num) return v.toDouble();
    if (v is String) {
      return double.tryParse(v.replaceAll(',', '').replaceAll('₹', '').trim()) ?? 0;
    }
    return 0;
  }

  static DateTime? _extractDate(String text) {
    const months = {
      'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4,  'may': 5,  'jun': 6,
      'jul': 7, 'aug': 8, 'sep': 9, 'oct': 10, 'nov': 11, 'dec': 12,
    };
    final m1 = RegExp(
      r'(\d{1,2})\s+(Jan|Feb|Mar|Apr|May|Jun|Jul|Aug|Sep|Oct|Nov|Dec)\s+(\d{4})',
      caseSensitive: false,
    ).firstMatch(text);
    if (m1 != null) {
      final mo = months[m1.group(2)!.toLowerCase()];
      if (mo != null) {
        return DateTime(int.parse(m1.group(3)!), mo, int.parse(m1.group(1)!));
      }
    }
    final m2 = RegExp(r'(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (m2 != null) {
      return DateTime(int.parse(m2.group(1)!), int.parse(m2.group(2)!), int.parse(m2.group(3)!));
    }
    final m3 = RegExp(r'(\d{2})/(\d{2})/(\d{4})').firstMatch(text);
    if (m3 != null) {
      return DateTime(int.parse(m3.group(3)!), int.parse(m3.group(2)!), int.parse(m3.group(1)!));
    }
    return null;
  }

  static DateTime? _tryDate(String str) => DateTime.tryParse(str);
}
