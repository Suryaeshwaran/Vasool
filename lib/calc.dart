import 'models/debtor.dart';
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
  // DL scheme: weekly payment check (DL List screen)
  // ---------------------------------------------------------------

  /// Weekly amount = total amount x 6%.
  static const double weeklyRate = 0.06;

  /// Start date older than this many days (and still unpaid) = outstanding.
  /// Exactly 117 days is NOT outstanding; 118+ is.
  static const int outstandingDays = 117;

  static double weeklyAmount(double p) => _r(p * weeklyRate);

  static DateTime _utcDay(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  /// Monday of the week (Mon-Sun) containing [d], as a UTC date.
  static DateTime _monday(DateTime d) =>
      DateTime.utc(d.year, d.month, d.day - (d.weekday - DateTime.monday));

  /// Start date older than [outstandingDays] and balance still > 0.
  static bool isOutstanding(Debtor d, {DateTime? today}) {
    if (d.balance <= 0) return false;
    final t = _utcDay(today ?? DateTime.now());
    return t.difference(_utcDay(d.start)).inDays > outstandingDays;
  }

  /// Monday / Sunday (local dates) of the week containing [today].
  static DateTime weekStart([DateTime? today]) {
    final m = _monday(today ?? DateTime.now());
    return DateTime(m.year, m.month, m.day);
  }

  static DateTime weekEnd([DateTime? today]) {
    final m = weekStart(today);
    return DateTime(m.year, m.month, m.day + 6);
  }

  /// Start date is not older than [outstandingDays] days (balance ignored).
  /// These are the customers counted in the Weekly Profit table on Home.
  static bool inWeeklyWindow(Debtor d, {DateTime? today}) {
    final t = _utcDay(today ?? DateTime.now());
    return t.difference(_utcDay(d.start)).inDays <= outstandingDays;
  }

  /// Number of weeks (Mon-Sun) that have started so far, INCLUDING the
  /// current week. Week 1 is the week containing start date + 1 day
  /// (same as the table in the details screen). 0 before that day.
  static int weeksStarted(DateTime start, DateTime today) {
    final first = DateTime(start.year, start.month, start.day + 1);
    final t = _utcDay(today);
    if (t.isBefore(_utcDay(first))) return 0;
    return _monday(t).difference(_monday(first)).inDays ~/ 7 + 1;
  }

  /// Weeks of weekly amount not yet covered, or null when nothing is due
  /// (paid up, closed, or outstanding - outstanding people get no !N alert).
  ///
  /// Tally rule: expected = weeks started x weekly amount; compared with the
  /// total received. A skipped week that is paid later (or paid double)
  /// clears itself automatically, and paying the current week clears it too.
  static int? weeklyMissed(Debtor d, {DateTime? today}) {
    if (d.balance <= 0) return null;
    final now = today ?? DateTime.now();
    if (isOutstanding(d, today: now)) return null;
    final w = weeklyAmount(d.principal);
    if (w <= 0) return null;
    final weeks = weeksStarted(d.start, now);
    if (weeks == 0) return null;
    final shortfall = _r(weeks * w - d.received);
    if (shortfall <= 0.009) return null;
    return ((shortfall - 0.009) / w).ceil().clamp(1, weeks);
  }

  // ---------------------------------------------------------------
  // Monthly scheme: missed due dates
  // ---------------------------------------------------------------

  /// k-th due date = start date + k months, same day of month
  /// (clamped to the last day: 31 Jan -> 28/29 Feb, 30/31 Mar ...).
  /// k = 0 is the FIRST due date = the start date itself.
  static DateTime monthlyDueDate(DateTime start, int k) {
    final first = DateTime(start.year, start.month + k, 1);
    final lastDay = DateTime(first.year, first.month + 1, 0).day;
    return DateTime(
        first.year, first.month, start.day > lastDay ? lastDay : start.day);
  }

  /// Returns null if the person is up to date (or the entry is closed).
  ///
  /// Rule (no grace period): the 1st due date is the start date, the 2nd is
  /// the same day next month, and so on. A due date counts as soon as it is
  /// today or earlier. Expected interest = due dates so far x மாத வட்டி;
  /// if collected is less than that, the difference is the shortfall -
  /// even when no payment has been recorded at all.
  static MonthlyOverdue? monthlyOverdue(MonthlyLoan l, {DateTime? today}) {
    if (l.interest <= 0) return null;
    if (l.balance <= 0) return null; // closed entry
    final n = today ?? DateTime.now();
    final t = DateTime(n.year, n.month, n.day);

    // number of due dates that have arrived (due date <= today)
    var cycles = 0;
    while (cycles < 1200 && !monthlyDueDate(l.start, cycles).isAfter(t)) {
      cycles++;
    }
    if (cycles == 0) return null;

    final shortfall = _r(cycles * l.interest - l.collected);
    if (shortfall <= 0.009) return null;

    // full months already covered by the payments made
    var paid = ((l.collected + 0.005) / l.interest).floor();
    if (paid > cycles) paid = cycles;
    var missed = cycles - paid;
    if (missed < 1) missed = 1;

    // oldest unpaid due date (0-based: paid months are due dates 0..paid-1)
    final first = monthlyDueDate(l.start, paid);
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