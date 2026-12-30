import { PreferencesStore } from '../storage/PreferencesStore';

const MS_PER_DAY: number = 86400000;
const KEY_FIRST_DAY_TS: string = 'first_day_timestamp';

/**
 * 校历与教学周计算工具
 * - 星期约定：1 = 周一 ... 7 = 周日
 * - 教学周约定：1..20 周
 */
export class SchoolCalendar {
  private firstDayMs: number;

  constructor(firstDayMs?: number) {
    if (firstDayMs !== undefined && firstDayMs > 0) {
      this.firstDayMs = SchoolCalendar.startOfDayMs(new Date(firstDayMs));
    } else {
      const saved: number = PreferencesStore.getInstance().getNumber(KEY_FIRST_DAY_TS, 0);
      if (saved > 0) {
        this.firstDayMs = SchoolCalendar.startOfDayMs(new Date(saved));
      } else {
        // 默认以当周所在学期参考周一兜底（联调后将由 nowStatus 自动校准）
        this.firstDayMs = SchoolCalendar.computeMondayMs(new Date());
      }
    }
  }

  static startOfDayMs(date: Date): number {
    const normalized: Date = new Date(date.getFullYear(), date.getMonth(), date.getDate());
    return normalized.getTime();
  }

  /**
   * 获取指定日期所在周的周一 00:00:00 毫秒时间戳
   */
  static computeMondayMs(date: Date): number {
    const dayOfWeek: number = SchoolCalendar.getDayOfWeek(date);
    const startMs: number = SchoolCalendar.startOfDayMs(date);
    return startMs - (dayOfWeek - 1) * MS_PER_DAY;
  }

  /**
   * 将 JS Date.getDay() (0=周日) 转为 1=周一..7=周日
   */
  static getDayOfWeek(date: Date): number {
    const raw: number = date.getDay();
    return raw === 0 ? 7 : raw;
  }

  /**
   * 根据后端返回的当前周（nowWeek）反推并持久化开学第一天（第 1 周周一）
   */
  static updateFirstDayFromNowWeek(nowWeek: number): number {
    const safeWeek: number = nowWeek >= 1 ? nowWeek : 1;
    const todayMondayMs: number = SchoolCalendar.computeMondayMs(new Date());
    const firstDayMs: number = todayMondayMs - (safeWeek - 1) * 7 * MS_PER_DAY;
    PreferencesStore.getInstance().putNumber(KEY_FIRST_DAY_TS, firstDayMs);
    return firstDayMs;
  }

  getFirstDayMs(): number {
    return this.firstDayMs;
  }

  /**
   * 获取指定日期（默认今天）处于第几教学周
   */
  getWeekOfTerm(targetDate: Date = new Date()): number {
    const diffDays: number = Math.floor(
      (SchoolCalendar.startOfDayMs(targetDate) - this.firstDayMs) / MS_PER_DAY
    );
    if (diffDays < 0) {
      return 0;
    }
    return Math.floor(diffDays / 7) + 1;
  }

  /**
   * 获取指定教学周与星期对应的日期（week: 1..20, weekday: 1..7）
   */
  getDateForWeekAndDay(week: number, weekday: number): Date {
    const offsetDays: number = (week - 1) * 7 + (weekday - 1);
    return new Date(this.firstDayMs + offsetDays * MS_PER_DAY);
  }

  /**
   * 获取某教学周周一所在的月份（1..12）
   */
  getMonthOfWeek(week: number): number {
    return this.getDateForWeekAndDay(week, 1).getMonth() + 1;
  }

  /**
   * 格式化 MM/DD
   */
  static formatMonthDay(date: Date): string {
    const m: number = date.getMonth() + 1;
    const d: number = date.getDate();
    return `${m}/${d}`;
  }

  /**
   * 判断两个日期是否为同一天
   */
  static isSameDay(a: Date, b: Date): boolean {
    return (
      a.getFullYear() === b.getFullYear() &&
      a.getMonth() === b.getMonth() &&
      a.getDate() === b.getDate()
    );
  }
}
