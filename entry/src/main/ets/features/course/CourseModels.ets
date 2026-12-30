import { SchoolCalendar } from '../../core/utils/SchoolCalendar';

/**
 * 单条学生课程记录（对齐 POST /magipoke-jwzx/kebiao）
 */
export interface StuLesson {
  course: string;
  course_num: string;
  type: string;
  teacher: string;
  classroom: string;
  week: number[];
  hash_day: number; // 0 = 周一 ... 6 = 周日
  begin_lesson: number; // 1..12
  period: number; // 连续节数
  rawWeek: string;
}

/**
 * 课表接口完整响应体
 */
export interface StuLessonBean {
  status: number;
  info: string;
  nowWeek: number;
  stuNum: string;
  version: string;
  data: StuLesson[];
}

/**
 * 课表网格绘制块（合并同一天同一时间段的冲突课程）
 */
export interface CourseBlock {
  key: string;
  dayIndex: number; // 0..6
  beginLesson: number; // 1..12
  period: number;
  lessons: StuLesson[];
  colorIndex: number;
  hasConflict: boolean;
}

interface SegmentEntry {
  firstWeek: number;
  label: string;
}

/**
 * 当前/下一节课程状态
 */
export enum CurrentLessonStatus {
  ONGOING = 'ongoing',
  UPCOMING = 'upcoming',
  NONE = 'none'
}

/**
 * 当前/下一节课程展示信息
 */
export interface CurrentLessonInfo {
  status: CurrentLessonStatus;
  lesson?: StuLesson;
  week: number;
  dateLabel: string;
  timeRange: string;
}

/**
 * 课表数据辅助函数
 */
export class CourseHelper {
  static readonly CLASS_START_TIMES: string[] = [
    '08:00', '08:55', '10:15', '11:10',
    '14:00', '14:55', '16:15', '17:10',
    '19:00', '19:55', '20:50', '21:45'
  ];

  static readonly CLASS_END_TIMES: string[] = [
    '08:45', '09:40', '11:00', '11:55',
    '14:45', '15:40', '17:00', '17:55',
    '19:45', '20:40', '21:35', '22:30'
  ];

  static readonly WEEKDAY_LABELS: string[] = ['一', '二', '三', '四', '五', '六', '日'];

  static isValidLesson(lesson: StuLesson): boolean {
    if (lesson.week === undefined || lesson.week.length === 0) {
      return false;
    }
    if (lesson.hash_day < 0 || lesson.hash_day > 6) {
      return false;
    }
    if (lesson.begin_lesson < 1 || lesson.begin_lesson > 12) {
      return false;
    }
    if (lesson.period <= 0 || lesson.begin_lesson + lesson.period - 1 > 12) {
      return false;
    }
    return true;
  }

  /**
   * 将周次数组排序去重并按连续区间分段格式化，例如 [2,3,4,5,6,8,9,10] -> "第2-6周，第8-10周"
   */
  static formatWeekSegments(weeks: number[]): string {
    const sorted: number[] = CourseHelper.uniqueSortedNumbers(weeks);
    if (sorted.length === 0) {
      return '';
    }
    const parts: string[] = [];
    let start: number = sorted[0];
    let prev: number = sorted[0];
    for (let i: number = 1; i < sorted.length; i++) {
      const cur: number = sorted[i];
      if (cur === prev + 1) {
        prev = cur;
      } else {
        parts.push(start === prev ? `第${start}周` : `第${start}-${prev}周`);
        start = cur;
        prev = cur;
      }
    }
    parts.push(start === prev ? `第${start}周` : `第${start}-${prev}周`);
    return parts.join('，');
  }

  static uniqueSortedNumbers(nums: number[]): number[] {
    const seen: Set<number> = new Set<number>();
    const result: number[] = [];
    for (let i: number = 0; i < nums.length; i++) {
      const n: number = nums[i];
      if (!seen.has(n)) {
        seen.add(n);
        result.push(n);
      }
    }
    result.sort((a: number, b: number) => a - b);
    return result;
  }

  /**
   * 判断两组周次是否存在交集（同一周同时上课）
   */
  static hasWeekOverlap(a: number[], b: number[]): boolean {
    const setA: Set<number> = new Set<number>(a);
    for (let i: number = 0; i < b.length; i++) {
      if (setA.has(b[i])) {
        return true;
      }
    }
    return false;
  }

  /**
   * 判断一组课程中是否存在真实时间冲突（任意两门课有重叠周次）
   */
  static hasAnyWeekConflict(lessons: StuLesson[], selectedWeek: number = 0): boolean {
    if (lessons.length <= 1) {
      return false;
    }
    if (selectedWeek > 0) {
      return true;
    }
    for (let i: number = 0; i < lessons.length; i++) {
      for (let j: number = i + 1; j < lessons.length; j++) {
        if (CourseHelper.hasWeekOverlap(lessons[i].week, lessons[j].week)) {
          return true;
        }
      }
    }
    return false;
  }

  /**
   * 合并同一时间段内相同课程的分段记录（保留分段周次标注，如 "第2-6周，第7-14周"）
   * 自定义日程（__custom__:）不参与合并以便单独编辑/删除
   */
  static mergeSameCourseLessons(lessons: StuLesson[]): StuLesson[] {
    const groupMap: Map<string, StuLesson[]> = new Map<string, StuLesson[]>();
    const outputOrder: string[] = [];
    const customLessons: StuLesson[] = [];

    for (let i: number = 0; i < lessons.length; i++) {
      const item: StuLesson = lessons[i];
      if (!CourseHelper.isValidLesson(item)) {
        continue;
      }
      if (item.course_num !== undefined && item.course_num.startsWith('__custom__:')) {
        customLessons.push(item);
        continue;
      }
      const key: string = `${item.course}__${item.hash_day}__${item.begin_lesson}__${item.period}`;
      const list: StuLesson[] | undefined = groupMap.get(key);
      if (list !== undefined) {
        list.push(item);
      } else {
        groupMap.set(key, [item]);
        outputOrder.push(key);
      }
    }

    const merged: StuLesson[] = [];
    for (let i: number = 0; i < outputOrder.length; i++) {
      const group: StuLesson[] | undefined = groupMap.get(outputOrder[i]);
      if (group === undefined || group.length === 0) {
        continue;
      }
      if (group.length === 1) {
        const single: StuLesson = group[0];
        const segText: string = CourseHelper.formatWeekSegments(single.week);
        merged.push({
          course: single.course,
          course_num: single.course_num,
          type: single.type,
          teacher: single.teacher,
          classroom: single.classroom,
          week: CourseHelper.uniqueSortedNumbers(single.week),
          hash_day: single.hash_day,
          begin_lesson: single.begin_lesson,
          period: single.period,
          rawWeek: segText.length > 0 ? segText : single.rawWeek
        });
        continue;
      }

      // 多条同课程记录合并：去重汇总周次、分段标注
      const allWeeks: number[] = [];
      const classrooms: string[] = [];
      const teachers: string[] = [];
      const segments: SegmentEntry[] = [];
      const first: StuLesson = group[0];

      for (let j: number = 0; j < group.length; j++) {
        const rec: StuLesson = group[j];
        for (let k: number = 0; k < rec.week.length; k++) {
          allWeeks.push(rec.week[k]);
        }
        const rm: string = rec.classroom !== undefined ? rec.classroom.trim() : '';
        if (rm.length > 0 && classrooms.indexOf(rm) < 0) {
          classrooms.push(rm);
        }
        const tc: string = rec.teacher !== undefined ? rec.teacher.trim() : '';
        if (tc.length > 0 && teachers.indexOf(tc) < 0) {
          teachers.push(tc);
        }
      }

      const hasMultiRooms: boolean = classrooms.length > 1;
      const seenLabels: Set<string> = new Set<string>();
      for (let j: number = 0; j < group.length; j++) {
        const rec: StuLesson = group[j];
        const recSorted: number[] = CourseHelper.uniqueSortedNumbers(rec.week);
        if (recSorted.length === 0) {
          continue;
        }
        const segText: string = CourseHelper.formatWeekSegments(recSorted);
        const rm: string = rec.classroom !== undefined ? rec.classroom.trim() : '';
        const label: string = hasMultiRooms && rm.length > 0 ? `${segText}(${rm})` : segText;
        if (!seenLabels.has(label)) {
          seenLabels.add(label);
          segments.push({ firstWeek: recSorted[0], label: label });
        }
      }
      segments.sort((a: SegmentEntry, b: SegmentEntry) => a.firstWeek - b.firstWeek);
      const labelList: string[] = [];
      for (let j: number = 0; j < segments.length; j++) {
        labelList.push(segments[j].label);
      }

      merged.push({
        course: first.course,
        course_num: first.course_num,
        type: first.type,
        teacher: teachers.length > 0 ? teachers.join(' / ') : first.teacher,
        classroom: classrooms.length > 0 ? classrooms[0] : first.classroom,
        week: CourseHelper.uniqueSortedNumbers(allWeeks),
        hash_day: first.hash_day,
        begin_lesson: first.begin_lesson,
        period: first.period,
        rawWeek: labelList.join('，')
      });
    }

    for (let i: number = 0; i < customLessons.length; i++) {
      merged.push(customLessons[i]);
    }
    return merged;
  }

  /**
   * 过滤并按天+起始节次合并为绘制块
   * - 先合并同课程的分段记录（不误报为冲突）
   * - selectedWeek === 0 表示整学期，1..20 表示指定教学周
   */
  static buildBlocksForWeek(lessons: StuLesson[], selectedWeek: number, paletteSize: number): CourseBlock[] {
    const mergedLessons: StuLesson[] = CourseHelper.mergeSameCourseLessons(lessons);
    const filtered: StuLesson[] = [];
    for (let i: number = 0; i < mergedLessons.length; i++) {
      const item: StuLesson = mergedLessons[i];
      if (!CourseHelper.isValidLesson(item)) {
        continue;
      }
      if (selectedWeek === 0 || item.week.indexOf(selectedWeek) >= 0) {
        filtered.push(item);
      }
    }

    const blockMap: Map<string, CourseBlock> = new Map<string, CourseBlock>();
    const colorMap: Map<string, number> = new Map<string, number>();
    let nextColor: number = 0;

    for (let i: number = 0; i < filtered.length; i++) {
      const item: StuLesson = filtered[i];
      const courseKey: string = item.course_num.length > 0 ? item.course_num : item.course;
      let colorIndex: number | undefined = colorMap.get(courseKey);
      if (colorIndex === undefined) {
        colorIndex = nextColor % Math.max(1, paletteSize);
        colorMap.set(courseKey, colorIndex);
        nextColor++;
      }

      const slotKey: string = `${item.hash_day}_${item.begin_lesson}`;
      const existing: CourseBlock | undefined = blockMap.get(slotKey);
      if (existing !== undefined) {
        existing.lessons.push(item);
        if (item.period > existing.period) {
          existing.period = item.period;
        }
      } else {
        const block: CourseBlock = {
          key: slotKey,
          dayIndex: item.hash_day,
          beginLesson: item.begin_lesson,
          period: item.period,
          lessons: [item],
          colorIndex: colorIndex,
          hasConflict: false
        };
        blockMap.set(slotKey, block);
      }
    }

    const result: CourseBlock[] = [];
    blockMap.forEach((value: CourseBlock) => {
      value.hasConflict = CourseHelper.hasAnyWeekConflict(value.lessons, selectedWeek);
      result.push(value);
    });
    return result;
  }

  static getTimeRangeLabel(beginLesson: number, period: number): string {
    const startIdx: number = Math.max(0, Math.min(11, beginLesson - 1));
    const endLesson: number = Math.min(12, beginLesson + period - 1);
    return `第 ${beginLesson}-${endLesson} 节 · ${CourseHelper.CLASS_START_TIMES[startIdx]} 起`;
  }

  static getClockRange(beginLesson: number, period: number): string {
    const startIdx: number = Math.max(0, Math.min(11, beginLesson - 1));
    const endIdx: number = Math.max(0, Math.min(11, beginLesson + period - 2));
    return `${CourseHelper.CLASS_START_TIMES[startIdx]} - ${CourseHelper.CLASS_END_TIMES[endIdx]}`;
  }

  private static parseClockMinutes(clock: string): number {
    const parts: string[] = clock.split(':');
    if (parts.length < 2) {
      return 0;
    }
    const h: number = parseInt(parts[0], 10);
    const m: number = parseInt(parts[1], 10);
    return (isNaN(h) ? 0 : h) * 60 + (isNaN(m) ? 0 : m);
  }

  private static formatRelativeDateLabel(targetDate: Date, week: number, dayIndex: number, now: Date): string {
    const todayStart: number = SchoolCalendar.startOfDayMs(now);
    const targetStart: number = SchoolCalendar.startOfDayMs(targetDate);
    const diffDays: number = Math.round((targetStart - todayStart) / 86400000);
    if (diffDays === 0) {
      return '今天';
    }
    if (diffDays === 1) {
      return '明天';
    }
    if (diffDays === 2) {
      return '后天';
    }
    return `第${week}周 周${CourseHelper.WEEKDAY_LABELS[dayIndex]}`;
  }

  /**
   * 查找当前正在上的课程；若当前无课则查找本学期剩余时间里的下一节课；若均无则返回 NONE
   */
  static findCurrentOrNextLesson(
    lessons: StuLesson[],
    calendar: SchoolCalendar,
    now: Date = new Date()
  ): CurrentLessonInfo {
    const nowMs: number = now.getTime();
    let bestNextMs: number = Number.MAX_SAFE_INTEGER;
    let bestNextLesson: StuLesson | undefined = undefined;
    let bestNextWeek: number = 0;
    let bestNextDate: Date = now;

    for (let i: number = 0; i < lessons.length; i++) {
      const lesson: StuLesson = lessons[i];
      if (!CourseHelper.isValidLesson(lesson)) {
        continue;
      }
      const startClock: string = CourseHelper.CLASS_START_TIMES[lesson.begin_lesson - 1];
      const endClock: string = CourseHelper.CLASS_END_TIMES[lesson.begin_lesson + lesson.period - 2];
      const startMin: number = CourseHelper.parseClockMinutes(startClock);
      const endMin: number = CourseHelper.parseClockMinutes(endClock);

      for (let j: number = 0; j < lesson.week.length; j++) {
        const w: number = lesson.week[j];
        if (w < 1) {
          continue;
        }
        const dayDate: Date = calendar.getDateForWeekAndDay(w, lesson.hash_day + 1);
        const dayStartMs: number = SchoolCalendar.startOfDayMs(dayDate);
        const lessonStartMs: number = dayStartMs + startMin * 60000;
        const lessonEndMs: number = dayStartMs + endMin * 60000;

        if (lessonStartMs <= nowMs && nowMs <= lessonEndMs) {
          return {
            status: CurrentLessonStatus.ONGOING,
            lesson: lesson,
            week: w,
            dateLabel: '今天',
            timeRange: `${startClock} - ${endClock}`
          };
        }

        if (lessonStartMs > nowMs && lessonStartMs < bestNextMs) {
          bestNextMs = lessonStartMs;
          bestNextLesson = lesson;
          bestNextWeek = w;
          bestNextDate = dayDate;
        }
      }
    }

    if (bestNextLesson !== undefined) {
      return {
        status: CurrentLessonStatus.UPCOMING,
        lesson: bestNextLesson,
        week: bestNextWeek,
        dateLabel: CourseHelper.formatRelativeDateLabel(bestNextDate, bestNextWeek, bestNextLesson.hash_day, now),
        timeRange: CourseHelper.getClockRange(bestNextLesson.begin_lesson, bestNextLesson.period)
      };
    }

    return {
      status: CurrentLessonStatus.NONE,
      week: 0,
      dateLabel: '',
      timeRange: ''
    };
  }
}
