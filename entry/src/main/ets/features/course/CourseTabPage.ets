import { Routes } from '../../app/Routes';
import {
  M3Card,
  M3CardVariant,
  M3EmptyState,
  M3FilledButton,
  M3FilterChip,
  M3LoadingView,
  M3TonalButton,
  M3TopAppBar
} from '../../core/components/M3Components';
import {
  AppStorageKeys,
  M3ColorScheme,
  M3Shapes,
  ThemeManager
} from '../../core/theme/M3Theme';
import { SchoolCalendar } from '../../core/utils/SchoolCalendar';
import { CourseGridView } from './CourseGridView';
import {
  CourseHelper,
  CurrentLessonInfo,
  CurrentLessonStatus,
  StuLesson,
  StuLessonBean
} from './CourseModels';
import { CourseRepository } from './CourseRepository';
import {
  CustomScheduleHelper,
  CustomScheduleItem,
  CustomScheduleRepository
} from './CustomScheduleRepository';

const WEEK_OPTIONS: number[] = [
  0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
  11, 12, 13, 14, 15, 16, 17, 18, 19, 20
];

const SELECTABLE_WEEKS: number[] = [
  1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
  11, 12, 13, 14, 15, 16, 17, 18, 19, 20
];

const DAY_OPTIONS: number[] = [0, 1, 2, 3, 4, 5, 6];
const PERIOD_OPTIONS: number[] = [1, 2, 3, 4];

/**
 * 个人课表主页面
 * - 顶部精简标题栏（点击标题弹出周次选择 Sheet）
 * - 单行当前/下一节课程卡片
 * - 支持左右 Swiper 滑切周次、离线缓存与离线弹窗提醒
 * - 点击课表空白处可添加/编辑/删除自定义日程
 */
@Component
export struct CourseTabPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;
  @StorageProp(AppStorageKeys.AUTH_LOGGED_IN) @Watch('onAuthChanged') isLoggedIn: boolean = false;
  @StorageProp(AppStorageKeys.AUTH_STU_NUM) @Watch('onAuthChanged') stuNum: string = '';
  onOpenDrawer?: () => void;

  @State lessons: StuLesson[] = [];
  @State selectedWeek: number = 1;
  @State nowWeek: number = 1;
  @State gridRowHeight: number = 52;
  @State isRefreshing: boolean = false;
  @State isInitialLoading: boolean = false;
  @State errorText: string = '';
  @State showSheet: boolean = false;
  @State activeSheetType: string = ''; // 'detail' | 'week' | 'custom_edit'
  @State detailLessons: StuLesson[] = [];
  @State isOfflineCache: boolean = false;
  @State cacheTimeLabel: string = '';
  @State currentLessonInfo: CurrentLessonInfo = {
    status: CurrentLessonStatus.NONE,
    week: 0,
    dateLabel: '',
    timeRange: ''
  };

  // 自定义日程表单状态
  @State editingCustomId: string = '';
  @State formTitle: string = '';
  @State formLocation: string = '';
  @State formNote: string = '';
  @State formDayIndex: number = 0;
  @State formBeginLesson: number = 1;
  @State formPeriod: number = 2;
  @State formWeeks: number[] = [];
  @State formError: string = '';

  private officialLessons: StuLesson[] = [];
  private customItems: CustomScheduleItem[] = [];
  private swiperController: SwiperController = new SwiperController();
  private refreshTimerId: number = -1;
  private hasShownOfflineDialog: boolean = false;
  private hasUserSelectedWeek: boolean = false;

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  private rebuildMergedLessons(): void {
    const merged: StuLesson[] = this.officialLessons.slice();
    for (let i: number = 0; i < this.customItems.length; i++) {
      merged.push(CustomScheduleHelper.toStuLesson(this.customItems[i]));
    }
    this.lessons = merged;
    this.recomputeCurrentLesson();
  }

  private loadCustomItems(): void {
    if (!this.isLoggedIn || this.stuNum.length === 0) {
      this.customItems = [];
      return;
    }
    this.customItems = CustomScheduleRepository.getInstance().getAll(this.stuNum);
  }

  private showOfflineCacheDialog(): void {
    const cacheSuffix: string = this.cacheTimeLabel.length > 0
      ? `（缓存时间：${this.cacheTimeLabel}）`
      : '';
    this.getUIContext().showAlertDialog({
      title: '当前处于离线模式',
      message: `未检测到网络连接，已为你加载本地缓存课表${cacheSuffix}。`,
      autoCancel: true,
      alignment: DialogAlignment.Center,
      primaryButton: {
        value: '重试',
        fontColor: this.colors().primary,
        action: () => {
          this.hasShownOfflineDialog = false;
          this.refreshCourses(false);
        }
      },
      secondaryButton: {
        value: '知道了',
        fontColor: this.colors().onSurfaceVariant,
        action: () => {
        }
      }
    });
  }

  private openDetailSheet(lessons: StuLesson[]): void {
    this.detailLessons = lessons;
    this.activeSheetType = 'detail';
    this.showSheet = true;
  }

  private openWeekSheet(): void {
    this.activeSheetType = 'week';
    this.showSheet = true;
  }

  private openCustomEditorForSlot(dayIndex: number, beginLesson: number): void {
    const defaultPeriod: number = beginLesson <= 11 ? 2 : 1;
    const defaultWeek: number = this.selectedWeek >= 1 ? this.selectedWeek : this.nowWeek;
    this.editingCustomId = '';
    this.formTitle = '';
    this.formLocation = '';
    this.formNote = '';
    this.formDayIndex = dayIndex;
    this.formBeginLesson = beginLesson;
    this.formPeriod = Math.min(defaultPeriod, 13 - beginLesson);
    this.formWeeks = [defaultWeek];
    this.formError = '';
    this.activeSheetType = 'custom_edit';
    this.showSheet = true;
  }

  private openCustomEditorForItem(customId: string): void {
    let found: CustomScheduleItem | null = null;
    for (let i: number = 0; i < this.customItems.length; i++) {
      if (this.customItems[i].id === customId) {
        found = this.customItems[i];
        break;
      }
    }
    if (found === null) {
      return;
    }
    this.editingCustomId = found.id;
    this.formTitle = found.title;
    this.formLocation = found.location;
    this.formNote = found.note;
    this.formDayIndex = found.dayIndex;
    this.formBeginLesson = found.beginLesson;
    this.formPeriod = found.period;
    this.formWeeks = found.weeks.slice();
    this.formError = '';
    this.activeSheetType = 'custom_edit';
    this.showSheet = true;
  }

  private toggleFormWeek(week: number): void {
    const idx: number = this.formWeeks.indexOf(week);
    if (idx >= 0) {
      const next: number[] = [];
      for (let i: number = 0; i < this.formWeeks.length; i++) {
        if (this.formWeeks[i] !== week) {
          next.push(this.formWeeks[i]);
        }
      }
      this.formWeeks = next;
    } else {
      const next: number[] = this.formWeeks.slice();
      next.push(week);
      next.sort((a: number, b: number) => a - b);
      this.formWeeks = next;
    }
  }

  private applyQuickWeeks(mode: string): void {
    if (mode === 'current') {
      const w: number = this.selectedWeek >= 1 ? this.selectedWeek : this.nowWeek;
      this.formWeeks = [w];
      return;
    }
    const next: number[] = [];
    for (let w: number = 1; w <= 20; w++) {
      if (mode === 'all') {
        next.push(w);
      } else if (mode === 'odd' && w % 2 === 1) {
        next.push(w);
      } else if (mode === 'even' && w % 2 === 0) {
        next.push(w);
      }
    }
    this.formWeeks = next;
  }

  private saveCustomSchedule(): void {
    const title: string = this.formTitle.trim();
    if (title.length === 0) {
      this.formError = '请输入日程标题';
      return;
    }
    if (this.formWeeks.length === 0) {
      this.formError = '请至少选择 1 个生效周次';
      return;
    }
    const safePeriod: number = Math.max(1, Math.min(this.formPeriod, 13 - this.formBeginLesson));
    const id: string = this.editingCustomId.length > 0 ? this.editingCustomId : `${Date.now()}`;
    const item: CustomScheduleItem = {
      id: id,
      title: title,
      location: this.formLocation.trim(),
      note: this.formNote.trim(),
      dayIndex: this.formDayIndex,
      beginLesson: this.formBeginLesson,
      period: safePeriod,
      weeks: this.formWeeks.slice().sort((a: number, b: number) => a - b)
    };
    this.customItems = CustomScheduleRepository.getInstance().upsert(this.stuNum, item);
    this.rebuildMergedLessons();
    this.showSheet = false;
  }

  private deleteCustomSchedule(customId: string): void {
    this.customItems = CustomScheduleRepository.getInstance().remove(this.stuNum, customId);
    this.rebuildMergedLessons();
    this.showSheet = false;
  }

  private jumpToCurrentWeek(week: number): void {
    const safeWeek: number = Math.max(1, Math.min(20, week));
    this.nowWeek = safeWeek;
    if (!this.hasUserSelectedWeek) {
      this.selectedWeek = safeWeek;
      this.swiperController.changeIndex(safeWeek, false);
    }
  }

  private formatCacheTime(ts: number): string {
    if (ts <= 0) {
      return '';
    }
    const d: Date = new Date(ts);
    const m: number = d.getMonth() + 1;
    const day: number = d.getDate();
    const h: string = d.getHours() < 10 ? `0${d.getHours()}` : `${d.getHours()}`;
    const min: string = d.getMinutes() < 10 ? `0${d.getMinutes()}` : `${d.getMinutes()}`;
    return `${m}/${day} ${h}:${min}`;
  }

  private recomputeCurrentLesson(): void {
    if (!this.isLoggedIn || this.lessons.length === 0) {
      this.currentLessonInfo = {
        status: CurrentLessonStatus.NONE,
        week: 0,
        dateLabel: '',
        timeRange: ''
      };
      return;
    }
    const calendar: SchoolCalendar = new SchoolCalendar();
    this.currentLessonInfo = CourseHelper.findCurrentOrNextLesson(this.lessons, calendar, new Date());
  }

  private selectWeek(week: number, animateSwiper: boolean = true): void {
    const safeWeek: number = Math.max(0, Math.min(20, week));
    this.hasUserSelectedWeek = true;
    this.selectedWeek = safeWeek;
    this.swiperController.changeIndex(safeWeek, animateSwiper);
  }

  aboutToAppear(): void {
    const guessedWeek: number = new SchoolCalendar().getWeekOfTerm();
    if (guessedWeek >= 1 && guessedWeek <= 20) {
      this.jumpToCurrentWeek(guessedWeek);
    }
    this.bootstrapCourses();
    if (this.refreshTimerId === -1) {
      this.refreshTimerId = setInterval(() => {
        this.recomputeCurrentLesson();
      }, 60000);
    }
  }

  aboutToDisappear(): void {
    if (this.refreshTimerId !== -1) {
      clearInterval(this.refreshTimerId);
      this.refreshTimerId = -1;
    }
  }

  onAuthChanged(): void {
    if (this.isLoggedIn && this.stuNum.length > 0) {
      this.bootstrapCourses();
    } else {
      this.officialLessons = [];
      this.customItems = [];
      this.lessons = [];
      this.errorText = '';
      this.isOfflineCache = false;
      this.cacheTimeLabel = '';
      this.recomputeCurrentLesson();
    }
  }

  private bootstrapCourses(): void {
    if (!this.isLoggedIn || this.stuNum.length === 0) {
      return;
    }
    this.loadCustomItems();
    const cached: StuLessonBean | null = CourseRepository.getInstance().getCachedCourses(this.stuNum);
    if (cached !== null) {
      this.officialLessons = cached.data;
      this.cacheTimeLabel = this.formatCacheTime(CourseRepository.getInstance().getCachedTimestamp(this.stuNum));
      if (cached.nowWeek >= 1 && cached.nowWeek <= 20) {
        this.jumpToCurrentWeek(cached.nowWeek);
      }
      this.rebuildMergedLessons();
      this.refreshCourses(false);
    } else {
      this.rebuildMergedLessons();
      this.refreshCourses(true);
    }
  }

  private async refreshCourses(showCenterLoading: boolean): Promise<void> {
    if (!this.isLoggedIn || this.stuNum.length === 0) {
      this.isRefreshing = false;
      return;
    }
    this.errorText = '';
    if (showCenterLoading) {
      this.isInitialLoading = true;
    }
    try {
      const bean: StuLessonBean = await CourseRepository.getInstance().fetchCourses(this.stuNum, true);
      this.officialLessons = bean.data;
      this.isOfflineCache = false;
      this.hasShownOfflineDialog = false;
      this.cacheTimeLabel = this.formatCacheTime(CourseRepository.getInstance().getCachedTimestamp(this.stuNum));
      if (bean.nowWeek >= 1 && bean.nowWeek <= 20) {
        this.jumpToCurrentWeek(bean.nowWeek);
      }
      this.rebuildMergedLessons();
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '课表加载失败';
      this.errorText = msg;
      if (this.officialLessons.length > 0) {
        this.isOfflineCache = true;
        this.cacheTimeLabel = this.formatCacheTime(CourseRepository.getInstance().getCachedTimestamp(this.stuNum));
        this.rebuildMergedLessons();
        if (!this.hasShownOfflineDialog) {
          this.hasShownOfflineDialog = true;
          this.showOfflineCacheDialog();
        }
      }
    } finally {
      this.isRefreshing = false;
      this.isInitialLoading = false;
    }
  }

  private getTitleText(): string {
    if (this.selectedWeek === 0) {
      return '整学期 ▾';
    }
    if (this.selectedWeek === this.nowWeek) {
      return `本周 · 第 ${this.selectedWeek} 周 ▾`;
    }
    return `第 ${this.selectedWeek} 周 ▾`;
  }

  @Builder
  private TopActions(): void {
    if (this.isLoggedIn && this.selectedWeek !== this.nowWeek) {
      M3TonalButton({
        label: '本周',
        onPressed: () => {
          this.selectWeek(this.nowWeek);
        }
      })
    }
  }

  @Builder
  private CurrentLessonBanner(): void {
    Column() {
      M3Card({
        variant: M3CardVariant.FILLED,
        cardPadding: 10,
        cornerRadius: M3Shapes.medium,
        onCardClick: () => {
          if (this.currentLessonInfo.lesson !== undefined) {
            this.openDetailSheet([this.currentLessonInfo.lesson]);
          }
        }
      }) {
        if (this.currentLessonInfo.status === CurrentLessonStatus.NONE || this.currentLessonInfo.lesson === undefined) {
          Text('本学期都没课啦~')
            .fontSize(13)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.colors().onSurface)
            .width('100%')
        } else {
          Row({ space: 8 }) {
            Text(this.currentLessonInfo.lesson.course)
              .fontSize(13.5)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.colors().onSurface)
              .maxLines(1)
              .textOverflow({ overflow: TextOverflow.Ellipsis })
              .layoutWeight(1)

            Text(this.currentLessonInfo.timeRange)
              .fontSize(11.5)
              .fontColor(this.colors().onSurfaceVariant)
              .maxLines(1)

            if (this.currentLessonInfo.lesson.classroom.length > 0) {
              Text(this.currentLessonInfo.lesson.classroom)
                .fontSize(11.5)
                .fontColor(this.colors().primary)
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }
      }
    }
    .width('100%')
    .padding({ left: 10, right: 10, top: 2, bottom: 4 })
    .backgroundColor(this.colors().surface)
  }

  @Builder
  private WeekPickerSheet(): void {
    Column({ space: 12 }) {
      Text('选择周次')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.colors().onSurface)
        .width('100%')
        .padding({ left: 20, right: 20, top: 18 })

      Scroll() {
        Grid() {
          ForEach(WEEK_OPTIONS, (week: number) => {
            GridItem() {
              Column() {
                Text(week === 0 ? '整学期' : `第${week}周`)
                  .fontSize(13)
                  .fontWeight(
                    (this.selectedWeek === week || week === this.nowWeek)
                      ? FontWeight.Bold
                      : FontWeight.Medium
                  )
                  .fontColor(
                    this.selectedWeek === week
                      ? this.colors().onPrimary
                      : (week === this.nowWeek
                        ? this.colors().primary
                        : this.colors().onSecondaryContainer)
                  )
              }
              .width('100%')
              .height(40)
              .justifyContent(FlexAlign.Center)
              .borderRadius(M3Shapes.medium)
              .backgroundColor(
                this.selectedWeek === week
                  ? this.colors().primary
                  : this.colors().surfaceContainerHigh
              )
              .border({
                width: (this.selectedWeek !== week && week === this.nowWeek) ? 1.2 : 0,
                color: (this.selectedWeek !== week && week === this.nowWeek)
                  ? this.colors().primary
                  : Color.Transparent
              })
              .onClick(() => {
                this.selectWeek(week);
                this.showSheet = false;
              })
            }
          }, (week: number) => `pick_wk_${week}_${this.nowWeek}`)
        }
        .columnsTemplate('1fr 1fr 1fr 1fr')
        .columnsGap(8)
        .rowsGap(8)
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
      }
      .width('100%')
      .align(Alignment.TopStart)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors().surface)
  }

  @Builder
  private CustomScheduleSheet(): void {
    Column({ space: 10 }) {
      Text(this.editingCustomId.length > 0 ? '编辑自定义日程' : '添加自定义日程')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.colors().onSurface)
        .width('100%')
        .padding({ left: 20, right: 20, top: 18 })

      Scroll() {
        Column({ space: 14 }) {
          // 标题
          Column({ space: 6 }) {
            Text('标题')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.colors().onSurfaceVariant)
            TextInput({ placeholder: '例如：社团例会、实验预习', text: this.formTitle })
              .width('100%')
              .height(44)
              .borderRadius(M3Shapes.medium)
              .backgroundColor(this.colors().surfaceContainerHigh)
              .fontColor(this.colors().onSurface)
              .placeholderColor(this.colors().outline)
              .padding({ left: 14, right: 14 })
              .onChange((val: string) => {
                this.formTitle = val;
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // 地点
          Column({ space: 6 }) {
            Text('地点（选填）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.colors().onSurfaceVariant)
            TextInput({ placeholder: '例如：3201 / 综合实验楼C212', text: this.formLocation })
              .width('100%')
              .height(44)
              .borderRadius(M3Shapes.medium)
              .backgroundColor(this.colors().surfaceContainerHigh)
              .fontColor(this.colors().onSurface)
              .placeholderColor(this.colors().outline)
              .padding({ left: 14, right: 14 })
              .onChange((val: string) => {
                this.formLocation = val;
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // 备注
          Column({ space: 6 }) {
            Text('备注（选填）')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.colors().onSurfaceVariant)
            TextInput({ placeholder: '补充说明或联系人', text: this.formNote })
              .width('100%')
              .height(44)
              .borderRadius(M3Shapes.medium)
              .backgroundColor(this.colors().surfaceContainerHigh)
              .fontColor(this.colors().onSurface)
              .placeholderColor(this.colors().outline)
              .padding({ left: 14, right: 14 })
              .onChange((val: string) => {
                this.formNote = val;
              })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // 星期与节数
          Column({ space: 8 }) {
            Text(`时间：周${CourseHelper.WEEKDAY_LABELS[this.formDayIndex]} · 第 ${this.formBeginLesson}-${Math.min(12, this.formBeginLesson + this.formPeriod - 1)} 节`)
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.colors().onSurfaceVariant)

            Scroll() {
              Row({ space: 6 }) {
                ForEach(DAY_OPTIONS, (d: number) => {
                  M3FilterChip({
                    label: `周${CourseHelper.WEEKDAY_LABELS[d]}`,
                    selected: this.formDayIndex === d,
                    onToggle: () => {
                      this.formDayIndex = d;
                    }
                  })
                }, (d: number) => `cs_day_${d}`)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .align(Alignment.Start)
            .scrollBar(BarState.Off)
            .width('100%')

            Row({ space: 6 }) {
              ForEach(PERIOD_OPTIONS, (p: number) => {
                if (this.formBeginLesson + p - 1 <= 12) {
                  M3FilterChip({
                    label: `${p} 节`,
                    selected: this.formPeriod === p,
                    onToggle: () => {
                      this.formPeriod = p;
                    }
                  })
                }
              }, (p: number) => `cs_p_${p}`)
            }
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          // 生效周次
          Column({ space: 8 }) {
            Text('生效周次')
              .fontSize(13)
              .fontWeight(FontWeight.Medium)
              .fontColor(this.colors().onSurfaceVariant)

            Scroll() {
              Row({ space: 6 }) {
                M3FilterChip({
                  label: '仅当前周',
                  selected: false,
                  onToggle: () => {
                    this.applyQuickWeeks('current');
                  }
                })
                M3FilterChip({
                  label: '全学期',
                  selected: this.formWeeks.length === 20,
                  onToggle: () => {
                    this.applyQuickWeeks('all');
                  }
                })
                M3FilterChip({
                  label: '单周',
                  selected: false,
                  onToggle: () => {
                    this.applyQuickWeeks('odd');
                  }
                })
                M3FilterChip({
                  label: '双周',
                  selected: false,
                  onToggle: () => {
                    this.applyQuickWeeks('even');
                  }
                })
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .align(Alignment.Start)
            .scrollBar(BarState.Off)
            .width('100%')

            Grid() {
              ForEach(SELECTABLE_WEEKS, (w: number) => {
                GridItem() {
                  Column() {
                    Text(`${w}`)
                      .fontSize(12)
                      .fontWeight(this.formWeeks.indexOf(w) >= 0 ? FontWeight.Bold : FontWeight.Normal)
                      .fontColor(
                        this.formWeeks.indexOf(w) >= 0
                          ? this.colors().onPrimary
                          : this.colors().onSurfaceVariant
                      )
                  }
                  .width('100%')
                  .height(34)
                  .justifyContent(FlexAlign.Center)
                  .borderRadius(M3Shapes.small)
                  .backgroundColor(
                    this.formWeeks.indexOf(w) >= 0
                      ? this.colors().primary
                      : this.colors().surfaceContainerHigh
                  )
                  .onClick(() => {
                    this.toggleFormWeek(w);
                  })
                }
              }, (w: number) => `cs_w_${w}`)
            }
            .columnsTemplate('1fr 1fr 1fr 1fr 1fr')
            .columnsGap(6)
            .rowsGap(6)
            .width('100%')
          }
          .width('100%')
          .alignItems(HorizontalAlign.Start)

          if (this.formError.length > 0) {
            Row() {
              Text(this.formError)
                .fontSize(13)
                .fontColor(this.colors().onErrorContainer)
                .layoutWeight(1)
            }
            .width('100%')
            .padding({ left: 12, right: 12, top: 8, bottom: 8 })
            .borderRadius(M3Shapes.medium)
            .backgroundColor(this.colors().errorContainer)
          }

          M3FilledButton({
            label: '保存日程',
            onPressed: () => {
              this.saveCustomSchedule();
            }
          })

          if (this.editingCustomId.length > 0) {
            Button({ type: ButtonType.Capsule, stateEffect: true }) {
              Text('删除此日程')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.colors().onErrorContainer)
            }
            .width('100%')
            .height(42)
            .backgroundColor(this.colors().errorContainer)
            .onClick(() => {
              this.deleteCustomSchedule(this.editingCustomId);
            })
          }

          Blank().height(24)
        }
        .width('100%')
        .padding({ left: 16, right: 16, top: 4 })
      }
      .width('100%')
      .align(Alignment.TopStart)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors().surface)
  }

  private getDetailSheetTitle(): string {
    if (this.detailLessons.length <= 1) {
      return '详情';
    }
    if (CourseHelper.hasAnyWeekConflict(this.detailLessons, this.selectedWeek)) {
      return '课程详情（存在时间冲突）';
    }
    return `课程详情（共 ${this.detailLessons.length} 门）`;
  }

  @Builder
  private CourseDetailSheet(): void {
    Column({ space: 12 }) {
      Text(this.getDetailSheetTitle())
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.colors().onSurface)
        .width('100%')
        .padding({ left: 20, right: 20, top: 18 })

      Scroll() {
        Column({ space: 12 }) {
          ForEach(this.detailLessons, (lesson: StuLesson, idx: number) => {
            M3Card({ variant: M3CardVariant.FILLED, cardPadding: 16 }) {
              Column({ space: 8 }) {
                Row() {
                  Text(lesson.course)
                    .fontSize(16)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.colors().onSurface)
                    .layoutWeight(1)
                  if (lesson.type.length > 0) {
                    Text(lesson.type)
                      .fontSize(11)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(
                        CustomScheduleHelper.isCustomLesson(lesson)
                          ? this.colors().onTertiaryContainer
                          : this.colors().onPrimaryContainer
                      )
                      .backgroundColor(
                        CustomScheduleHelper.isCustomLesson(lesson)
                          ? this.colors().tertiaryContainer
                          : this.colors().primaryContainer
                      )
                      .borderRadius(M3Shapes.full)
                      .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                  }
                }
                .width('100%')

                Text(`时间：周${CourseHelper.WEEKDAY_LABELS[lesson.hash_day]} · ${CourseHelper.getTimeRangeLabel(lesson.begin_lesson, lesson.period)}`)
                  .fontSize(13)
                  .fontColor(this.colors().onSurfaceVariant)
                Text(`${CustomScheduleHelper.isCustomLesson(lesson) ? '地点' : '教室'}：${lesson.classroom.length > 0 ? lesson.classroom : '待定'}`)
                  .fontSize(13)
                  .fontColor(this.colors().onSurfaceVariant)
                if (CustomScheduleHelper.isCustomLesson(lesson)) {
                  if (lesson.teacher.length > 0) {
                    Text(`备注：${lesson.teacher}`)
                      .fontSize(13)
                      .fontColor(this.colors().onSurfaceVariant)
                  }
                } else {
                  Text(`教师：${lesson.teacher.length > 0 ? lesson.teacher : '未知'}`)
                    .fontSize(13)
                    .fontColor(this.colors().onSurfaceVariant)
                }
                Text(`周次：${lesson.rawWeek}`)
                  .fontSize(13)
                  .fontColor(this.colors().onSurfaceVariant)

                if (CustomScheduleHelper.isCustomLesson(lesson)) {
                  Row({ space: 12 }) {
                    M3TonalButton({
                      label: '编辑日程',
                      onPressed: () => {
                        this.openCustomEditorForItem(CustomScheduleHelper.extractCustomId(lesson));
                      }
                    })
                    Text('删除')
                      .fontSize(13)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().error)
                      .onClick(() => {
                        this.deleteCustomSchedule(CustomScheduleHelper.extractCustomId(lesson));
                      })
                  }
                  .width('100%')
                  .margin({ top: 4 })
                  .alignItems(VerticalAlign.Center)
                } else if (lesson.course_num.length > 0) {
                  Text(`课程号：${lesson.course_num}`)
                    .fontSize(12)
                    .fontColor(this.colors().outline)
                }
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }, (lesson: StuLesson, idx: number) => `${lesson.course_num}_${idx}`)
        }
        .width('100%')
        .padding({ left: 16, right: 16, bottom: 28 })
      }
      .width('100%')
      .align(Alignment.TopStart)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors().surface)
  }

  @Builder
  private ActiveSheet(): void {
    if (this.activeSheetType === 'week') {
      this.WeekPickerSheet()
    } else if (this.activeSheetType === 'custom_edit') {
      this.CustomScheduleSheet()
    } else {
      this.CourseDetailSheet()
    }
  }

  build() {
    Column() {
      M3TopAppBar({
        title: this.isLoggedIn ? this.getTitleText() : '课表',
        barHeight: 48,
        showMenu: true,
        onMenuClick: () => {
          if (this.onOpenDrawer !== undefined) {
            this.onOpenDrawer();
          }
        },
        onTitleClick: () => {
          if (this.isLoggedIn) {
            this.openWeekSheet();
          }
        },
        trailing: () => {
          this.TopActions();
        }
      })

      if (!this.isLoggedIn) {
        Column() {
          M3EmptyState({
            iconText: '▦',
            title: '登录后查看个人课表',
            description: '支持整学期与单周切换、自定义日程、离线缓存及红岩统一账号自动续期。',
            actionLabel: '前往登录',
            onAction: () => {
              this.pageStack.pushPathByName(Routes.LOGIN, null);
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Start)
      } else {
        if (this.lessons.length > 0) {
          this.CurrentLessonBanner()
        }

        if (this.isInitialLoading && this.lessons.length === 0) {
          Column() {
            M3LoadingView()
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else if (this.errorText.length > 0 && this.lessons.length === 0) {
          Column() {
            M3EmptyState({
              iconText: '!',
              title: '课表加载失败',
              description: this.errorText,
              actionLabel: '重新加载',
              onAction: () => {
                this.refreshCourses(true);
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else {
          Refresh({ refreshing: $$this.isRefreshing }) {
            Swiper(this.swiperController) {
              ForEach(WEEK_OPTIONS, (week: number) => {
                Scroll() {
                  Column() {
                    CourseGridView({
                      lessons: this.lessons,
                      selectedWeek: week,
                      nowWeek: this.nowWeek,
                      rowHeight: this.gridRowHeight,
                      onSelectLessons: (clicked: StuLesson[]) => {
                        this.openDetailSheet(clicked);
                      },
                      onClickEmptySlot: (dayIndex: number, beginLesson: number) => {
                        this.openCustomEditorForSlot(dayIndex, beginLesson);
                      }
                    })
                    Blank().height(this.navBarHeight)
                  }
                }
                .align(Alignment.TopStart)
                .width('100%')
                .height('100%')
                .scrollBar(BarState.Off)
              }, (week: number) => `course_page_${week}`)
            }
            .index(this.selectedWeek)
            .indicator(false)
            .loop(false)
            .cachedCount(1)
            .width('100%')
            .height('100%')
            .onAreaChange((_oldVal: Area, newVal: Area) => {
              const h: number = Number(newVal.height);
              if (!isNaN(h) && h > 200) {
                const computed: number = Math.max(44, Math.floor((h - 46 - this.navBarHeight) / 12));
                if (Math.abs(computed - this.gridRowHeight) >= 1) {
                  this.gridRowHeight = computed;
                }
              }
            })
            .onAppear(() => {
              this.swiperController.changeIndex(this.selectedWeek, false);
            })
            .onAnimationStart((_index: number, targetIndex: number) => {
              if (this.selectedWeek !== targetIndex) {
                this.hasUserSelectedWeek = true;
                this.selectedWeek = targetIndex;
              }
            })
            .onChange((index: number) => {
              if (this.selectedWeek !== index) {
                this.hasUserSelectedWeek = true;
                this.selectedWeek = index;
              }
            })
          }
          .layoutWeight(1)
          .onRefreshing(() => {
            this.refreshCourses(false);
          })
        }
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors().background)
    .bindSheet($$this.showSheet, this.ActiveSheet(), {
      detents: [SheetSize.MEDIUM, SheetSize.LARGE],
      backgroundColor: this.colors().surface,
      dragBar: true
    })
  }
}
