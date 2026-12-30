import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Reusable real-time line chart powered by FL Chart.
class MonitoringChart extends StatelessWidget {
  const MonitoringChart({
    super.key,
    required this.title,
    required this.unit,
    required this.currentValue,
    required this.values,
    required this.lineColor,
    this.fractionDigits = 1,
  });

  final String title;
  final String unit;
  final double? currentValue;
  final List<double> values;
  final Color lineColor;
  final int fractionDigits;

  @override
  Widget build(BuildContext context) {
    final spots = <FlSpot>[
      for (var i = 0; i < values.length; i++) FlSpot(i.toDouble(), values[i]),
    ];

    double minY = 0;
    double maxY = 10;
    if (values.isNotEmpty) {
      final rawMin = values.reduce((a, b) => a < b ? a : b);
      final rawMax = values.reduce((a, b) => a > b ? a : b);
      final span = (rawMax - rawMin).abs();
      final padding = span < 0.5 ? 1.0 : span * 0.2;
      minY = (rawMin - padding).clamp(0, double.infinity);
      maxY = rawMax + padding;
      if (maxY <= minY) maxY = minY + 1;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: lineColor.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    currentValue == null
                        ? '- $unit'
                        : '${currentValue!.toStringAsFixed(fractionDigits)} $unit',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: lineColor,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 160,
              child: spots.length < 2
                  ? Center(
                      child: Text(
                        spots.isEmpty
                            ? 'Menunggu data grafik...'
                            : 'Mengumpulkan titik data berikutnya...',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    )
                  : LineChart(
                      LineChartData(
                        minY: minY,
                        maxY: maxY,
                        gridData: FlGridData(
                          show: true,
                          drawVerticalLine: false,
                          horizontalInterval: (maxY - minY) / 4,
                          getDrawingHorizontalLine: (_) => const FlLine(
                            color: AppTheme.borderSubtle,
                            strokeWidth: 1,
                          ),
                        ),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              reservedSize: 44,
                              interval: (maxY - minY) / 4,
                              getTitlesWidget: (val, _) => Text(
                                val.toStringAsFixed(fractionDigits > 1 ? 1 : 0),
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                        borderData: FlBorderData(show: false),
                        lineBarsData: [
                          LineChartBarData(
                            spots: spots,
                            isCurved: true,
                            curveSmoothness: 0.25,
                            color: lineColor,
                            barWidth: 2.5,
                            isStrokeCapRound: true,
                            dotData: FlDotData(
                              show: spots.length <= 12,
                            ),
                            belowBarData: BarAreaData(
                              show: true,
                              color: lineColor.withValues(alpha: 0.12),
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
