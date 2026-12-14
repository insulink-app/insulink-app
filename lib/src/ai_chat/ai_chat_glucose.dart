/// Glucose figures of one group of readings in mg/dL: mean, extremes and the
/// share in, below and above the consensus range of 70 to 180.
class AiChatGlucose {
  const AiChatGlucose(this.readings);

  static const low = 70;
  static const high = 180;

  final List<int> readings;

  Map<String, Object> toJson() => {
    'mean': (readings.reduce((sum, value) => sum + value) / readings.length)
        .round(),
    'min': readings.reduce((lowest, value) => value < lowest ? value : lowest),
    'max': readings.reduce(
      (highest, value) => value > highest ? value : highest,
    ),
    'tir_pct': _percent((value) => value >= low && value <= high),
    'below_pct': _percent((value) => value < low),
    'above_pct': _percent((value) => value > high),
    'readings': readings.length,
  };

  int _percent(bool Function(int value) matches) =>
      (readings.where(matches).length * 100 / readings.length).round();
}
