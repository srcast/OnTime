// worked minutes and profit of a day (week/month analysis) or of a month (year analysis)
class DayTotals {
  const DayTotals({this.minutesWorked = 0, this.profit = 0});

  static const zero = DayTotals();

  final int minutesWorked;
  final double profit;

  double get hours => minutesWorked / 60;

  DayTotals operator +(DayTotals other) => DayTotals(
    minutesWorked: minutesWorked + other.minutesWorked,
    profit: profit + other.profit,
  );
}
