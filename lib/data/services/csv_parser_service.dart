import 'dart:io';

/// Intermediate model — trade data only, no emotional fields yet
class ParsedTrade {
  final String symbol;
  final String tradeType;
  final double entryPrice;
  final double exitPrice;
  final double quantity;
  final DateTime entryTime;
  final DateTime exitTime;
  final String? notes;

  double get pnl => (exitPrice - entryPrice) * quantity;
  bool get isWin => pnl > 0;

  ParsedTrade({
    required this.symbol,
    required this.tradeType,
    required this.entryPrice,
    required this.exitPrice,
    required this.quantity,
    required this.entryTime,
    required this.exitTime,
    this.notes,
  });
}

enum CsvFormat { traderMind, zerodha, upstox, unknown }

class CsvParserService {
  /// Detects format and parses trades from a CSV file.
  static Future<List<ParsedTrade>> parse(File file) async {
    final lines = await file.readAsLines();
    if (lines.isEmpty) throw Exception('CSV file is empty.');

    final header = lines.first.toLowerCase();
    final format = _detectFormat(header);

    if (format == CsvFormat.unknown) {
      throw Exception(
          'Unrecognised CSV format. Please use the TraderMind template, '
          'or export from Zerodha / Upstox trade book.');
    }

    final dataLines = lines.skip(1).where((l) => l.trim().isNotEmpty).toList();

    switch (format) {
      case CsvFormat.traderMind:
        return _parseTraderMind(dataLines);
      case CsvFormat.zerodha:
        return _parseZerodha(dataLines);
      case CsvFormat.upstox:
        return _parseUpstox(dataLines);
      case CsvFormat.unknown:
        return [];
    }
  }

  static CsvFormat _detectFormat(String header) {
    if (header.contains('entryprice') || header.contains('entry price')) {
      return CsvFormat.traderMind;
    }
    // Zerodha: has "trade id" and "order execution time"
    if (header.contains('trade id') || header.contains('order execution time')) {
      return CsvFormat.zerodha;
    }
    // Upstox: has "order_id" and "order_type"
    if (header.contains('order_id') || header.contains('order_type')) {
      return CsvFormat.upstox;
    }
    return CsvFormat.unknown;
  }

  // ─── TraderMind format ───────────────────────────────────────────────────
  // Symbol,TradeType,EntryPrice,ExitPrice,Quantity,EntryDate,EntryTime,ExitDate,ExitTime,Notes
  static List<ParsedTrade> _parseTraderMind(List<String> lines) {
    final trades = <ParsedTrade>[];
    for (final line in lines) {
      final cols = _splitCsv(line);
      if (cols.length < 9) continue;
      try {
        trades.add(ParsedTrade(
          symbol: cols[0].trim().toUpperCase(),
          tradeType: cols[1].trim(),
          entryPrice: double.parse(cols[2].trim()),
          exitPrice: double.parse(cols[3].trim()),
          quantity: double.parse(cols[4].trim()),
          entryTime: _parseDateTime(cols[5].trim(), cols[6].trim()),
          exitTime: _parseDateTime(cols[7].trim(), cols[8].trim()),
          notes: cols.length > 9 ? cols[9].trim() : null,
        ));
      } catch (_) {
        continue; // skip malformed rows
      }
    }
    return trades;
  }

  // ─── Zerodha Trade Book format ───────────────────────────────────────────
  // Symbol,ISIN,Trade Date,Exchange,Segment,Series,Trade Type,Auction,Quantity,Price,Trade ID,Order ID,Order Execution Time
  static List<ParsedTrade> _parseZerodha(List<String> lines) {
    // Group raw orders by symbol+date, then pair BUY with SELL
    final buyOrders = <String, List<_RawOrder>>{};
    final sellOrders = <String, List<_RawOrder>>{};

    for (final line in lines) {
      final cols = _splitCsv(line);
      if (cols.length < 13) continue;
      try {
        final symbol = cols[0].trim().toUpperCase();
        final tradeDate = cols[2].trim(); // dd-mm-yyyy
        final tradeType = cols[6].trim().toUpperCase();
        final quantity = double.parse(cols[8].trim());
        final price = double.parse(cols[9].trim());
        final execTimeStr = cols[12].trim(); // HH:mm:ss

        final dateTime = _parseZerodhaDateTime(tradeDate, execTimeStr);
        final key = '$symbol|$tradeDate';
        final order = _RawOrder(symbol: symbol, price: price, quantity: quantity, time: dateTime);

        if (tradeType == 'BUY') {
          buyOrders.putIfAbsent(key, () => []).add(order);
        } else if (tradeType == 'SELL') {
          sellOrders.putIfAbsent(key, () => []).add(order);
        }
      } catch (_) {
        continue;
      }
    }

    return _matchOrders(buyOrders, sellOrders, 'Scalp');
  }

  // ─── Upstox Trade Book format ────────────────────────────────────────────
  // instrument_name,quantity,price,trade_id,order_id,exchange,segment,order_type,trade_time
  static List<ParsedTrade> _parseUpstox(List<String> lines) {
    final buyOrders = <String, List<_RawOrder>>{};
    final sellOrders = <String, List<_RawOrder>>{};

    for (final line in lines) {
      final cols = _splitCsv(line);
      if (cols.length < 9) continue;
      try {
        final symbol = cols[0].trim().toUpperCase();
        final quantity = double.parse(cols[1].trim());
        final price = double.parse(cols[2].trim());
        final orderType = cols[7].trim().toUpperCase();
        final tradeTimeStr = cols[8].trim(); // ISO 8601 or DD-MM-YYYY HH:mm:ss

        final dateTime = DateTime.tryParse(tradeTimeStr) ?? _parseUpstoxDateTime(tradeTimeStr);
        final dateKey = '${dateTime.year}-${dateTime.month}-${dateTime.day}';
        final key = '$symbol|$dateKey';
        final order = _RawOrder(symbol: symbol, price: price, quantity: quantity, time: dateTime);

        if (orderType == 'BUY') {
          buyOrders.putIfAbsent(key, () => []).add(order);
        } else if (orderType == 'SELL') {
          sellOrders.putIfAbsent(key, () => []).add(order);
        }
      } catch (_) {
        continue;
      }
    }

    return _matchOrders(buyOrders, sellOrders, 'Scalp');
  }

  // ─── Match BUY/SELL orders into trades ──────────────────────────────────
  static List<ParsedTrade> _matchOrders(
    Map<String, List<_RawOrder>> buyOrders,
    Map<String, List<_RawOrder>> sellOrders,
    String defaultTradeType,
  ) {
    final trades = <ParsedTrade>[];
    final allKeys = {...buyOrders.keys, ...sellOrders.keys};

    for (final key in allKeys) {
      final buys = buyOrders[key] ?? [];
      final sells = sellOrders[key] ?? [];
      if (buys.isEmpty || sells.isEmpty) continue;

      // Weighted average entry and exit
      final totalBuyQty = buys.fold(0.0, (s, o) => s + o.quantity);
      final totalSellQty = sells.fold(0.0, (s, o) => s + o.quantity);
      final avgBuy = buys.fold(0.0, (s, o) => s + o.price * o.quantity) / totalBuyQty;
      final avgSell = sells.fold(0.0, (s, o) => s + o.price * o.quantity) / totalSellQty;
      final qty = totalBuyQty < totalSellQty ? totalBuyQty : totalSellQty;

      final entryTime = buys.map((o) => o.time).reduce((a, b) => a.isBefore(b) ? a : b);
      final exitTime = sells.map((o) => o.time).reduce((a, b) => a.isAfter(b) ? a : b);
      final symbol = buys.first.symbol;

      trades.add(ParsedTrade(
        symbol: symbol,
        tradeType: defaultTradeType,
        entryPrice: double.parse(avgBuy.toStringAsFixed(2)),
        exitPrice: double.parse(avgSell.toStringAsFixed(2)),
        quantity: qty,
        entryTime: entryTime,
        exitTime: exitTime.isBefore(entryTime) ? entryTime.add(const Duration(minutes: 1)) : exitTime,
      ));
    }

    trades.sort((a, b) => b.entryTime.compareTo(a.entryTime));
    return trades;
  }

  // ─── Date/time helpers ───────────────────────────────────────────────────
  static DateTime _parseDateTime(String date, String time) {
    // Accepts: yyyy-MM-dd or dd/MM/yyyy or dd-MM-yyyy
    final parts = date.contains('-')
        ? date.split('-')
        : date.split('/');

    int year, month, day;
    if (parts[0].length == 4) {
      year = int.parse(parts[0]);
      month = int.parse(parts[1]);
      day = int.parse(parts[2]);
    } else {
      day = int.parse(parts[0]);
      month = int.parse(parts[1]);
      year = int.parse(parts[2]);
    }

    final timeParts = time.split(':');
    final hour = timeParts.isNotEmpty ? int.tryParse(timeParts[0]) ?? 9 : 9;
    final minute = timeParts.length > 1 ? int.tryParse(timeParts[1]) ?? 0 : 0;

    return DateTime(year, month, day, hour, minute);
  }

  // Zerodha: "15-01-2024" + "09:30:00"
  static DateTime _parseZerodhaDateTime(String date, String time) {
    final d = date.split('-');
    final t = time.split(':');
    return DateTime(
      int.parse(d[2]), int.parse(d[1]), int.parse(d[0]),
      int.tryParse(t[0]) ?? 9, int.tryParse(t[1]) ?? 0,
    );
  }

  // Upstox: "15-01-2024 09:30:00"
  static DateTime _parseUpstoxDateTime(String raw) {
    final parts = raw.split(' ');
    if (parts.length < 2) return DateTime.now();
    return _parseDateTime(parts[0], parts[1]);
  }

  // Simple CSV splitter — handles quoted fields
  static List<String> _splitCsv(String line) {
    final result = <String>[];
    final buffer = StringBuffer();
    bool inQuotes = false;

    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        inQuotes = !inQuotes;
      } else if (ch == ',' && !inQuotes) {
        result.add(buffer.toString());
        buffer.clear();
      } else {
        buffer.write(ch);
      }
    }
    result.add(buffer.toString());
    return result;
  }

  /// Returns the TraderMind CSV template as a string
  static String get templateCsv => '''Symbol,TradeType,EntryPrice,ExitPrice,Quantity,EntryDate,EntryTime,ExitDate,ExitTime,Notes
NIFTY,Scalp,19500.00,19650.00,50,2024-01-15,09:30,2024-01-15,10:15,Example trade
BANKNIFTY,Options Buy,44000.00,44500.00,25,2024-01-15,10:30,2024-01-15,14:45,
''';
}

class _RawOrder {
  final String symbol;
  final double price;
  final double quantity;
  final DateTime time;
  _RawOrder({required this.symbol, required this.price, required this.quantity, required this.time});
}
