import { ApiPaths } from '../../core/config/ApiConfig';
import { HttpClient } from '../../core/network/HttpClient';
import { PreferencesStore } from '../../core/storage/PreferencesStore';
import { Logger } from '../../core/utils/Logger';
import { SchoolCalendar } from '../../core/utils/SchoolCalendar';
import { CourseHelper, StuLesson, StuLessonBean } from './CourseModels';

const TAG: string = 'CourseRepository';

/**
 * 课表数据仓库（个人课表 + 同学课表共用）
 * - 支持本地 Preferences 离线缓存与 nowWeek 自动校准
 */
export class CourseRepository {
  private static instance: CourseRepository | null = null;

  static getInstance(): CourseRepository {
    if (CourseRepository.instance === null) {
      CourseRepository.instance = new CourseRepository();
    }
    return CourseRepository.instance;
  }

  private getCacheKey(stuNum: string): string {
    return `course_cache_${stuNum}`;
  }

  private getCacheTimeKey(stuNum: string): string {
    return `course_cache_time_${stuNum}`;
  }

  getCachedTimestamp(stuNum: string): number {
    if (stuNum.length === 0) {
      return 0;
    }
    return PreferencesStore.getInstance().getNumber(this.getCacheTimeKey(stuNum), 0);
  }

  clearCachedCourses(stuNum: string): void {
    if (stuNum.length === 0) {
      return;
    }
    const store: PreferencesStore = PreferencesStore.getInstance();
    store.remove(this.getCacheKey(stuNum));
    store.remove(this.getCacheTimeKey(stuNum));
    Logger.info(TAG, `Cleared cached courses for ${stuNum}`);
  }

  getCachedCourses(stuNum: string): StuLessonBean | null {
    if (stuNum.length === 0) {
      return null;
    }
    const raw: string = PreferencesStore.getInstance().getString(this.getCacheKey(stuNum), '');
    if (raw.length === 0) {
      return null;
    }
    try {
      const parsed: StuLessonBean = JSON.parse(raw) as StuLessonBean;
      if (parsed.data !== undefined && Array.isArray(parsed.data)) {
        return parsed;
      }
      return null;
    } catch (err) {
      Logger.warn(TAG, `Failed to parse cached courses for ${stuNum}: ${String(err)}`);
      return null;
    }
  }

  async fetchCourses(stuNum: string, updateCalendar: boolean = true): Promise<StuLessonBean> {
    const trimmed: string = stuNum.trim();
    const form: Record<string, string> = {
      'stu_num': trimmed
    };
    const bean: StuLessonBean = await HttpClient.getInstance().postFormRaw<StuLessonBean>(
      ApiPaths.COURSE_STUDENT,
      form,
      true
    );
    const validLessons: StuLesson[] = [];
    if (bean.data !== undefined && Array.isArray(bean.data)) {
      for (let i: number = 0; i < bean.data.length; i++) {
        const item: StuLesson = bean.data[i];
        if (CourseHelper.isValidLesson(item)) {
          validLessons.push(item);
        }
      }
    }
    const normalized: StuLessonBean = {
      status: bean.status,
      info: bean.info,
      nowWeek: typeof bean.nowWeek === 'number' ? bean.nowWeek : 1,
      stuNum: trimmed,
      version: bean.version !== undefined ? bean.version : '',
      data: validLessons
    };

    if (updateCalendar && normalized.nowWeek >= 1 && normalized.nowWeek <= 25) {
      SchoolCalendar.updateFirstDayFromNowWeek(normalized.nowWeek);
    }

    PreferencesStore.getInstance().putString(this.getCacheKey(trimmed), JSON.stringify(normalized));
    PreferencesStore.getInstance().putNumber(this.getCacheTimeKey(trimmed), Date.now());
    Logger.info(TAG, `Fetched ${validLessons.length} lessons for ${trimmed} (nowWeek=${normalized.nowWeek})`);
    return normalized;
  }
}
