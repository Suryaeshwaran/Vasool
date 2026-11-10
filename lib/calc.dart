/// All money formulas live here. Change rates/rules in this file only.
class Calc {
  /// Loan period: end date = start date + this many days.
  static const int loanDays = 116;

  /// மூன்று மாத வட்டி: 5% x 3 -> 15% of principal (shown only, not in balance)
  static const double interestRate = 0.05 * 3;

  /// Monthly scheme: choices for the வட்டி combo (percent per month)
  static const List<int> monthlyRates = [3, 4, 5, 6];
  static const int defaultMonthlyRate = 3;

  static double _r(double v) => (v * 100).roundToDouble() / 100;

  /// மாத வட்டி = மொத்த தொகை x (3 / 4 / 5 / 6)%
  static double monthlyInterest(double p,
          [int ratePercent = defaultMonthlyRate]) =>
      _r(p * ratePercent / 100);

  /// முடிவு தேதி = ஆரம்ப தேதி + 116 days
  static DateTime endDate(DateTime start) =>
      DateTime(start.year, start.month, start.day + loanDays);

  /// P = amount actually handed to the debtor.
  static double interest(double p) => _r(p * interestRate);

  /// Amount to collect = P.
  static double totalDue(double p) => _r(p);

  /// நிலுவை / பாக்கி = P - received.
  static double balance(double p, double received) =>
      _r(totalDue(p) - received);
}