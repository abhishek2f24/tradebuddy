class TradeType {
  static const List<String> values = [
    'Scalp',
    'Swing',
    'Momentum',
    'Breakout',
    'Reversal',
    'Options Buy',
    'Options Sell',
    'Futures',
  ];
}

class RulingEmotion {
  static const String fear = 'Fear';
  static const String greed = 'Greed';
  static const String boredom = 'Boredom';
  static const String revenge = 'Revenge';
  static const String confident = 'Confident';
  static const String fomo = 'FOMO';
  static const String calm = 'Calm';

  static const List<String> values = [
    calm,
    confident,
    fear,
    greed,
    boredom,
    revenge,
    fomo,
  ];
}

class MistakeType {
  static const String none = 'None';
  static const String overtrade = 'Overtrade';
  static const String revengeTrade = 'Revenge Trade';
  static const String brokeRules = 'Broke Rules';
  static const String ignoredSignal = 'Ignored Signal';
  static const String oversized = 'Oversized Position';
  static const String earlyExit = 'Early Exit';
  static const String lateEntry = 'Late Entry';
  static const String noStopLoss = 'No Stop Loss';

  static const List<String> values = [
    none,
    overtrade,
    revengeTrade,
    brokeRules,
    ignoredSignal,
    oversized,
    earlyExit,
    lateEntry,
    noStopLoss,
  ];
}
