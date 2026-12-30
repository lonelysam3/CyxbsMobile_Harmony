import { PreferencesStore } from '../../core/storage/PreferencesStore';
import { Logger } from '../../core/utils/Logger';
import { StuLesson } from './CourseModels';

const TAG: string = 'CustomScheduleRepository';
export const CUSTOM_COURSE_PREFIX: string = '__custom__:';

/**
 * 自定义日程数据模型（按学号本地持久化）
 */
export interface CustomScheduleItem {
  id: string;
  title: string;
  location: string;
  note: string;
  dayIndex: number; // 0 = 周一 ... 6 = 周日
  beginLesson: number; // 1..12
  period: number; // 1..4
  weeks: number[]; // 1..20
}

export class CustomScheduleHelper {
  static isCustomLesson(lesson: StuLesson): boolean {
    return lesson.course_num !== undefined && lesson.course_num.startsWith(CUSTOM_COURSE_PREFIX);
  }

  static extractCustomId(lesson: StuLesson): string {
    if (!CustomScheduleHelper.isCustomLesson(lesson)) {
      return '';
    }
    return lesson.course_num.substring(CUSTOM_COURSE_PREFIX.length);
  }

  static formatWeeksSummary(weeks: number[]): string {
    if (weeks.length === 0) {
      return '';
    }
    const sorted: number[] = weeks.slice().sort((a: number, b: number) => a - b);
    const parts: string[] = [];
    let start: number = sorted[0];
    let prev: number = sorted[0];
    for (let i: number = 1; i < sorted.length; i++) {
      const cur: number = sorted[i];
      if (cur === prev + 1) {
        prev = cur;
      } else {
        parts.push(start === prev ? `${start}周` : `${start}-${prev}周`);
        start = cur;
        prev = cur;
      }
    }
    parts.push(start === prev ? `${start}周` : `${start}-${prev}周`);
    return parts.join(',');
  }

  static toStuLesson(item: CustomScheduleItem): StuLesson {
    const safeWeeks: number[] = item.weeks.slice().sort((a: number, b: number) => a - b);
    const lesson: StuLesson = {
      course: item.title,
      course_num: `${CUSTOM_COURSE_PREFIX}${item.id}`,
      type: '自定义日程',
      teacher: item.note,
      classroom: item.location,
      week: safeWeeks,
      hash_day: item.dayIndex,
      begin_lesson: item.beginLesson,
      period: item.period,
      rawWeek: CustomScheduleHelper.formatWeeksSummary(safeWeeks)
    };
    return lesson;
  }
}

/**
 * 自定义日程本地存储仓库
 */
export class CustomScheduleRepository {
  private static instance: CustomScheduleRepository | null = null;

  static getInstance(): CustomScheduleRepository {
    if (CustomScheduleRepository.instance === null) {
      CustomScheduleRepository.instance = new CustomScheduleRepository();
    }
    return CustomScheduleRepository.instance;
  }

  private getKey(stuNum: string): string {
    return `custom_schedule_${stuNum}`;
  }

  getAll(stuNum: string): CustomScheduleItem[] {
    if (stuNum.length === 0) {
      return [];
    }
    const raw: string = PreferencesStore.getInstance().getString(this.getKey(stuNum), '');
    if (raw.length === 0) {
      return [];
    }
    try {
      const parsed: CustomScheduleItem[] = JSON.parse(raw) as CustomScheduleItem[];
      return Array.isArray(parsed) ? parsed : [];
    } catch (err) {
      Logger.warn(TAG, `Failed to parse custom schedules for ${stuNum}: ${String(err)}`);
      return [];
    }
  }

  private saveAll(stuNum: string, items: CustomScheduleItem[]): void {
    PreferencesStore.getInstance().putString(this.getKey(stuNum), JSON.stringify(items));
  }

  upsert(stuNum: string, item: CustomScheduleItem): CustomScheduleItem[] {
    const current: CustomScheduleItem[] = this.getAll(stuNum);
    let updated: boolean = false;
    const next: CustomScheduleItem[] = [];
    for (let i: number = 0; i < current.length; i++) {
      if (current[i].id === item.id) {
        next.push(item);
        updated = true;
      } else {
        next.push(current[i]);
      }
    }
    if (!updated) {
      next.push(item);
    }
    this.saveAll(stuNum, next);
    Logger.info(TAG, `Saved custom schedule "${item.title}" for ${stuNum} (total=${next.length})`);
    return next;
  }

  remove(stuNum: string, id: string): CustomScheduleItem[] {
    const current: CustomScheduleItem[] = this.getAll(stuNum);
    const next: CustomScheduleItem[] = [];
    for (let i: number = 0; i < current.length; i++) {
      if (current[i].id !== id) {
        next.push(current[i]);
      }
    }
    this.saveAll(stuNum, next);
    Logger.info(TAG, `Removed custom schedule ${id} for ${stuNum} (total=${next.length})`);
    return next;
  }
}
