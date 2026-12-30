import { AppStorageKeys, M3ColorScheme, M3Shapes, ThemeManager } from '../../core/theme/M3Theme';
import { SchoolCalendar } from '../../core/utils/SchoolCalendar';
import { CourseBlock, CourseHelper, StuLesson } from './CourseModels';
import { CustomScheduleHelper } from './CustomScheduleRepository';

const TIME_COL_WIDTH: number = 34;
const DEFAULT_ROW_HEIGHT: number = 52;
const LESSON_ROWS: number[] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12];
const DAY_INDICES: number[] = [0, 1, 2, 3, 4, 5, 6];

/**
 * 可复用的 Material Design 3 课表网格组件（个人课表与同学课表共用）
 */
@Component
export struct CourseGridView {
  @Prop lessons: StuLesson[] = [];
  @Prop selectedWeek: number = 0; // 0 = 整学期, 1..20 = 周视图
  @Prop nowWeek: number = 1;
  @Prop rowHeight: number = DEFAULT_ROW_HEIGHT;
  onSelectLessons?: (lessons: StuLesson[]) => void;
  onClickEmptySlot?: (dayIndex: number, beginLesson: number) => void;

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @State nowMinutes: number = 0;

  private timeTimerId: number = -1;

  aboutToAppear(): void {
    this.refreshCurrentTime();
    this.timeTimerId = setInterval(() => {
      this.refreshCurrentTime();
    }, 60000);
  }

  aboutToDisappear(): void {
    if (this.timeTimerId !== -1) {
      clearInterval(this.timeTimerId);
      this.timeTimerId = -1;
    }
  }

  private refreshCurrentTime(): void {
    const now: Date = new Date();
    this.nowMinutes = now.getHours() * 60 + now.getMinutes();
  }

  private shouldShowTimeSpoke(): boolean {
    return this.selectedWeek === this.nowWeek || this.selectedWeek === 0;
  }

  private parseMinutes(clock: string): number {
    const parts: string[] = clock.split(':');
    if (parts.length < 2) {
      return 0;
    }
    const h: number = parseInt(parts[0], 10);
    const m: number = parseInt(parts[1], 10);
    return (isNaN(h) ? 0 : h) * 60 + (isNaN(m) ? 0 : m);
  }

  private computeTimeSpokeY(): number {
    const rowH: number = this.getRowHeight();
    const totalH: number = rowH * 12;
    const firstStart: number = this.parseMinutes(CourseHelper.CLASS_START_TIMES[0]);
    const lastEnd: number = this.parseMinutes(CourseHelper.CLASS_END_TIMES[11]);
    if (this.nowMinutes <= firstStart) {
      return 8;
    }
    if (this.nowMinutes >= lastEnd) {
      return totalH - 8;
    }
    for (let i: number = 0; i < 12; i++) {
      const s: number = this.parseMinutes(CourseHelper.CLASS_START_TIMES[i]);
      const e: number = this.parseMinutes(CourseHelper.CLASS_END_TIMES[i]);
      if (this.nowMinutes >= s && this.nowMinutes <= e) {
        const y: number = (i + (this.nowMinutes - s) / Math.max(1, e - s)) * rowH;
        return Math.max(8, Math.min(totalH - 8, y));
      }
      if (i < 11) {
        const nextS: number = this.parseMinutes(CourseHelper.CLASS_START_TIMES[i + 1]);
        if (this.nowMinutes > e && this.nowMinutes < nextS) {
          return (i + 1) * rowH;
        }
      }
    }
    return totalH - 8;
  }

  private isCustomBlock(block: CourseBlock): boolean {
    return block.lessons.length > 0 && CustomScheduleHelper.isCustomLesson(block.lessons[0]);
  }

  private getRowHeight(): number {
    return this.rowHeight >= 40 ? this.rowHeight : DEFAULT_ROW_HEIGHT;
  }

  /**
   * 按每行固定字符数换行，超过最大行数时末尾替换为省略号
   */
  private formatWrapped(text: string, charsPerLine: number, maxLines: number): string {
    const cleaned: string = text.replace(/\s+/g, '');
    if (cleaned.length === 0 || charsPerLine <= 0 || maxLines <= 0) {
      return '';
    }
    const maxChars: number = charsPerLine * maxLines;
    const isTruncated: boolean = cleaned.length > maxChars;
    const target: string = isTruncated
      ? (maxChars > 1 ? `${cleaned.substring(0, maxChars - 1)}…` : '…')
      : cleaned;
    const lines: string[] = [];
    for (let i: number = 0; i < target.length; i += charsPerLine) {
      lines.push(target.substring(i, Math.min(target.length, i + charsPerLine)));
    }
    return lines.join('\n');
  }

  private getTitleMaxLines(period: number): number {
    if (period >= 3) {
      return 4;
    }
    if (period === 2) {
      return 3;
    }
    return 1;
  }

  private getRoomMaxLines(period: number): number {
    return period >= 2 ? 2 : 1;
  }

  /**
   * 简化实验楼教室显示：仅保留教室编号（如 "综合实验大楼C212" -> "C212"）
   */
  private formatClassroomDisplay(classroom: string): string {
    const trimmed: string = classroom.trim();
    if (trimmed.indexOf('实验') >= 0) {
      const match: RegExpMatchArray | null = trimmed.match(/[A-Za-z]+\d+[A-Za-z0-9-]*|\d{3,4}[A-Za-z]?/);
      if (match !== null && match.length > 0) {
        return match[0];
      }
    }
    return trimmed;
  }

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  private getHeaderMonthLabel(): string {
    if (this.selectedWeek === 0) {
      return '整\n学期';
    }
    const calendar: SchoolCalendar = new SchoolCalendar();
    return `${calendar.getMonthOfWeek(this.selectedWeek)}月`;
  }

  private getDayDateLabel(dayIndex: number): string {
    if (this.selectedWeek === 0) {
      return '';
    }
    const calendar: SchoolCalendar = new SchoolCalendar();
    const date: Date = calendar.getDateForWeekAndDay(this.selectedWeek, dayIndex + 1);
    return `${date.getDate()}日`;
  }

  private isTodayColumn(dayIndex: number): boolean {
    if (this.selectedWeek === 0) {
      return false;
    }
    const calendar: SchoolCalendar = new SchoolCalendar();
    const date: Date = calendar.getDateForWeekAndDay(this.selectedWeek, dayIndex + 1);
    return SchoolCalendar.isSameDay(date, new Date());
  }

  private getBlocksForDay(dayIndex: number): CourseBlock[] {
    const paletteSize: number = this.colors().courseColors.length;
    const all: CourseBlock[] = CourseHelper.buildBlocksForWeek(this.lessons, this.selectedWeek, paletteSize);
    const result: CourseBlock[] = [];
    for (let i: number = 0; i < all.length; i++) {
      if (all[i].dayIndex === dayIndex) {
        result.push(all[i]);
      }
    }
    return result;
  }

  build() {
    Column() {
      // 顶部星期与日期表头
      Row() {
        Column() {
          Text(this.getHeaderMonthLabel())
            .fontSize(11)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.colors().onSurfaceVariant)
            .textAlign(TextAlign.Center)
            .lineHeight(14)
        }
        .width(TIME_COL_WIDTH)
        .height(38)
        .justifyContent(FlexAlign.Center)

        ForEach(DAY_INDICES, (dayIndex: number) => {
          Column({ space: 2 }) {
            Text(CourseHelper.WEEKDAY_LABELS[dayIndex])
              .fontSize(12)
              .fontWeight(this.isTodayColumn(dayIndex) ? FontWeight.Bold : FontWeight.Medium)
              .fontColor(
                this.isTodayColumn(dayIndex)
                  ? this.colors().onPrimaryContainer
                  : this.colors().onSurface
              )
            if (this.selectedWeek > 0) {
              Text(this.getDayDateLabel(dayIndex))
                .fontSize(10)
                .fontColor(
                  this.isTodayColumn(dayIndex)
                    ? this.colors().onPrimaryContainer
                    : this.colors().onSurfaceVariant
                )
            }
          }
          .layoutWeight(1)
          .height(34)
          .margin({ left: 2, right: 2 })
          .borderRadius(M3Shapes.small)
          .backgroundColor(
            this.isTodayColumn(dayIndex)
              ? this.colors().primaryContainer
              : Color.Transparent
          )
          .justifyContent(FlexAlign.Center)
        }, (dayIndex: number) => `hdr_${dayIndex}_${this.selectedWeek}`)
      }
      .width('100%')
      .padding({ right: 6, top: 4, bottom: 4 })
      .backgroundColor(this.colors().surface)

      Divider()
        .color(this.colors().outlineVariant)
        .strokeWidth(0.5)

      // 12 节 × 7 天课程网格主体 + 当前时间辐条指示线
      Stack({ alignContent: Alignment.TopStart }) {
        Row() {
          // 左侧节次时间轴
          Column() {
            ForEach(LESSON_ROWS, (lessonNum: number) => {
              Column({ space: 2 }) {
                Text(`${lessonNum}`)
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().onSurface)
                Text(CourseHelper.CLASS_START_TIMES[lessonNum - 1])
                  .fontSize(8)
                  .fontColor(this.colors().onSurfaceVariant)
              }
              .width(TIME_COL_WIDTH)
              .height(this.getRowHeight())
              .justifyContent(FlexAlign.Center)
            }, (lessonNum: number) => `row_${lessonNum}`)
          }
          .width(TIME_COL_WIDTH)

          // 右侧 7 天课表列
          ForEach(DAY_INDICES, (dayIndex: number) => {
            Stack({ alignContent: Alignment.TopStart }) {
              // 网格参考线
              Column() {
                ForEach(LESSON_ROWS, (rowNum: number) => {
                  Column()
                    .width('100%')
                    .height(this.getRowHeight())
                    .border({
                      width: { bottom: 0.5 },
                      color: this.colors().outlineVariant
                    })
                    .opacity(0.45)
                    .onClick(() => {
                      if (this.onClickEmptySlot !== undefined) {
                        this.onClickEmptySlot(dayIndex, rowNum);
                      }
                    })
                }, (rowNum: number) => `bg_${dayIndex}_${rowNum}`)
              }
              .width('100%')
              .height(this.getRowHeight() * 12)

              // 课程色块
              ForEach(this.getBlocksForDay(dayIndex), (block: CourseBlock) => {
                Column() {
                  Text(this.formatWrapped(block.lessons[0].course, 2, this.getTitleMaxLines(block.period)))
                    .fontSize(11)
                    .fontWeight(FontWeight.Medium)
                    .fontColor(
                      this.isCustomBlock(block)
                        ? this.colors().onTertiaryContainer
                        : this.colors().courseTextColors[block.colorIndex]
                    )
                    .maxLines(this.getTitleMaxLines(block.period))
                    .textOverflow({ overflow: TextOverflow.Ellipsis })
                    .lineHeight(14)
                    .textAlign(TextAlign.Center)
                    .width('100%')

                  Column({ space: 2 }) {
                    if (block.lessons.length > 1) {
                      Text(block.hasConflict ? `+${block.lessons.length - 1}` : `${block.lessons.length}门`)
                        .fontSize(8)
                        .fontWeight(FontWeight.Bold)
                        .fontColor(
                          block.hasConflict
                            ? this.colors().onError
                            : this.colors().onSecondaryContainer
                        )
                        .backgroundColor(
                          block.hasConflict
                            ? this.colors().error
                            : this.colors().secondaryContainer
                        )
                        .borderRadius(M3Shapes.full)
                        .padding({ left: 4, right: 4, top: 1, bottom: 1 })
                    }

                    if (block.lessons[0].classroom.length > 0) {
                      Text(
                        this.formatWrapped(
                          this.formatClassroomDisplay(block.lessons[0].classroom),
                          4,
                          this.getRoomMaxLines(block.period)
                        )
                      )
                        .fontSize(9.5)
                        .fontColor(
                          this.isCustomBlock(block)
                            ? this.colors().onTertiaryContainer
                            : this.colors().courseTextColors[block.colorIndex]
                        )
                        .opacity(0.88)
                        .lineHeight(12)
                        .maxLines(this.getRoomMaxLines(block.period))
                        .textOverflow({ overflow: TextOverflow.Ellipsis })
                        .textAlign(TextAlign.Center)
                        .width('100%')
                    }
                  }
                  .width('100%')
                  .alignItems(HorizontalAlign.Center)
                }
                .width('100%')
                .height(block.period * this.getRowHeight() - 4)
                .padding({ left: 2, right: 2, top: 4, bottom: 4 })
                .alignItems(HorizontalAlign.Center)
                .justifyContent(FlexAlign.SpaceBetween)
                .borderRadius(M3Shapes.medium)
                .backgroundColor(
                  this.isCustomBlock(block)
                    ? this.colors().tertiaryContainer
                    : this.colors().courseColors[block.colorIndex]
                )
                .border(
                  this.isCustomBlock(block)
                    ? { width: 1, color: this.colors().tertiary, style: BorderStyle.Dashed }
                    : { width: 0, color: Color.Transparent }
                )
                .position({
                  x: 0,
                  y: (block.beginLesson - 1) * this.getRowHeight() + 2
                })
                .onClick(() => {
                  if (this.onSelectLessons !== undefined) {
                    this.onSelectLessons(block.lessons);
                  }
                })
              }, (block: CourseBlock) => `${block.key}_${this.selectedWeek}_${block.lessons.length}_${this.getRowHeight()}`)
            }
            .layoutWeight(1)
            .height(this.getRowHeight() * 12)
            .padding({ left: 2, right: 2 })
          }, (dayIndex: number) => `col_${dayIndex}`)
        }
        .width('100%')
        .padding({ right: 6, bottom: 6 })
        .alignItems(VerticalAlign.Top)

        if (this.shouldShowTimeSpoke()) {
          Row() {
            Column()
              .width(6)
              .height(6)
              .margin({ left: TIME_COL_WIDTH - 3 })
              .borderRadius(M3Shapes.full)
              .backgroundColor(this.colors().primary)

            Column()
              .layoutWeight(1)
              .height(1.2)
              .backgroundColor(this.colors().primary)
              .opacity(0.55)
              .margin({ right: 6 })
          }
          .width('100%')
          .height(8)
          .alignItems(VerticalAlign.Center)
          .position({ x: 0, y: this.computeTimeSpokeY() - 4 })
          .hitTestBehavior(HitTestMode.None)
        }
      }
      .width('100%')
    }
    .width('100%')
    .backgroundColor(this.colors().background)
  }
}
