/**
 * 纯整数公历日期工具，完全规避时区与夏令时偏差。
 * 数据存储约定：日期统一用 epochDay（自 1970-01-01 起算的天数）存为 number。
 */
export class LocalDateLite {
  readonly year: number;
  readonly month: number; // 1..12
  readonly day: number;   // 1..31

  constructor(year: number, month: number, day: number) {
    this.year = year;
    this.month = month;
    this.day = day;
  }

  static today(): LocalDateLite {
    const now = new Date();
    return new LocalDateLite(now.getFullYear(), now.getMonth() + 1, now.getDate());
  }

  static isLeapYear(year: number): boolean {
    return (year % 4 === 0 && year % 100 !== 0) || (year % 400 === 0);
  }

  static daysInMonth(year: number, month: number): number {
    const days: number[] = [0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if (month === 2 && LocalDateLite.isLeapYear(year)) {
      return 29;
    }
    return days[month];
  }

  /** Howard Hinnant 算法：纯整数转换，无时区误差 */
  toEpochDay(): number {
    const y = this.year - (this.month <= 2 ? 1 : 0);
    const era = Math.floor((y >= 0 ? y : y - 399) / 400);
    const yoe = y - era * 400;
    const doy = Math.floor((153 * (this.month + (this.month > 2 ? -3 : 9)) + 2) / 5) + this.day - 1;
    const doe = yoe * 365 + Math.floor(yoe / 4) - Math.floor(yoe / 100) + doy;
    return era * 146097 + doe - 719468;
  }

  static fromEpochDay(epochDay: number): LocalDateLite {
    const z = epochDay + 719468;
    const era = Math.floor((z >= 0 ? z : z - 146096) / 146097);
    const doe = z - era * 146097;
    const yoe = Math.floor((doe - Math.floor(doe / 1460) + Math.floor(doe / 36524) - Math.floor(doe / 146096)) / 365);
    const y = yoe + era * 400;
    const doy = doe - (365 * yoe + Math.floor(yoe / 4) - Math.floor(yoe / 100));
    const mp = Math.floor((5 * doy + 2) / 153);
    const d = doy - Math.floor((153 * mp + 2) / 5) + 1;
    const m = mp + (mp < 10 ? 3 : -9);
    return new LocalDateLite(y + (m <= 2 ? 1 : 0), m, d);
  }

  plusDays(days: number): LocalDateLite {
    return LocalDateLite.fromEpochDay(this.toEpochDay() + days);
  }

  /** 带 anchorDay 防漂移的月份推算：1月31日 +1月 = 2月28/29日，再 +1月 = 3月31日 */
  plusMonthsWithAnchor(months: number, anchorDay: number): LocalDateLite {
    const totalMonths = this.year * 12 + (this.month - 1) + months;
    const targetYear = Math.floor(totalMonths / 12);
    const targetMonth = (totalMonths % 12) + 1;
    const maxDay = LocalDateLite.daysInMonth(targetYear, targetMonth);
    const clampedDay = Math.min(Math.max(1, anchorDay), maxDay);
    return new LocalDateLite(targetYear, targetMonth, clampedDay);
  }

  daysUntil(target: LocalDateLite): number {
    return target.toEpochDay() - this.toEpochDay();
  }

  toIsoString(): string {
    const m = this.month < 10 ? `0${this.month}` : `${this.month}`;
    const d = this.day < 10 ? `0${this.day}` : `${this.day}`;
    return `${this.year}-${m}-${d}`;
  }
}
