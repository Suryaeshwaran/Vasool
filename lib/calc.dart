import 'models/monthly_loan.dart';

/// One Monthly person who has missed one or more interest due dates.
class MonthlyOverdue {
  final MonthlyLoan loan;

  /// Number of monthly interest payments not yet received.
  final int monthsMissed;

  /// Interest still to collect (expected so far - collected).
  final double shortfall;

  /// Oldest unpaid due date.
  final DateTime firstMissedDue;

  /// Days since [firstMissedDue].
  final int daysLate;

  const MonthlyOverdue({
    required this.loan,
    required this.monthsMissed,
    required this.shortfall,
    required this.firstMissedDue,
    required this.daysLate,
  });
}

/// All money formulas live here. Change rates/rules in this file only.
class Calc {
  /// Loan period: end date = start date + this many days.
  static const int loanDays = 116;

  /// மூன்று மாத வட்டி: 5% x 3 -> 15% of principal (shown only, not in balance)
  static const double interestRate = 0.05 * 3;

  /// Monthly scheme: choices for the வட்டி combo (percent per month)
  static const List<int> monthlyRates = [3, 4, 5, 6];
  static const int defaultMonthlyRate = 3;

  /// Monthly scheme: days allowed after a due date before the person is
  /// treated as having missed it. Change here only.
  static const int graceDays = 3;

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

  // ---------------------------------------------------------------
  // Monthly scheme: missed due dates
  // ---------------------------------------------------------------

  /// k-th due date = start date + k months, same day of month
  /// (clamped to the last day: 31 Jan -> 28/29 Feb, 30/31 Mar ...).
  static DateTime monthlyDueDate(DateTime start, int k) {
    final first = DateTime(start.year, start.month + k, 1);
    final lastDay = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(
        first.year, first.month, start.day > lastDay ? lastDay : start.day);
  }

  /// Returns null if the person is up to date.
  ///
  /// Rule: a due date counts as missed once [graceDays] have passed after
  /// it. Expected interest = missed-or-paid due dates x மாத வட்டி; if
  /// collected is less than that, the difference is the shortfall.
  static MonthlyOverdue? monthlyOverdue(MonthlyLoan l, {DateTime? today}) {
    if (l.interest <= 0) return null;
    final n = today ?? DateTime.now();
    final t = DateTime(n.year, n.month, n.day);

    // number of due dates whose grace period has already ended
    var cycles = 0;
    while (cycles < 1200) {
      final due = monthlyDueDate(l.start, cycles + 1);
      final limit = DateTime(due.year, due.month, due.day + graceDays);
      if (t.isAfter(limit)) {
        cycles++;
      } else {
        break;
      }
    }
    if (cycles == 0) return null;

    final shortfall = _r(cycles * l.interest - l.collected);
    if (shortfall <= 0.009) return null;

    // full months already covered by the payments made
    var paid = ((l.collected + 0.005) / l.interest).floor();
    if (paid > cycles) paid = cycles;
    var missed = cycles - paid;
    if (missed < 1) missed = 1;

    final first = monthlyDueDate(l.start, paid + 1);
    return MonthlyOverdue(
      loan: l,
      monthsMissed: missed,
      shortfall: shortfall,
      firstMissedDue: first,
      daysLate: t.difference(first).inDays,
    );
  }

  /// All overdue people, most months missed first, then longest overdue.
  static List<MonthlyOverdue> monthlyOverdueList(List<MonthlyLoan> loans,
      {DateTime? today}) {
    final out = <MonthlyOverdue>[];
    for (final l in loans) {
      final o = monthlyOverdue(l, today: today);
      if (o != null) out.add(o);
    }
    out.sort((a, b) {
      final c = b.monthsMissed.compareTo(a.monthsMissed);
      return c != 0 ? c : b.daysLate.compareTo(a.daysLate);
    });
    return out;
  }
}