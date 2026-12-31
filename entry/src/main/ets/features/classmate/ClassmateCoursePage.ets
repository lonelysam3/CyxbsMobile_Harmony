import { Routes } from '../../app/Routes';
import {
  M3Card,
  M3CardVariant,
  M3EmptyState,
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
import { CourseGridView } from '../course/CourseGridView';
import { CourseHelper, StuLesson, StuLessonBean } from '../course/CourseModels';
import { CourseRepository } from '../course/CourseRepository';
import { StudentItem } from './ClassmateModels';
import { ClassmateRepository } from './ClassmateRepository';

const WEEK_OPTIONS: number[] = [
  0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
  11, 12, 13, 14, 15, 16, 17, 18, 19, 20
];

/**
 * 同学课表页面（Material Design 3 搜索栏、点击卡片直达课表、复用 M3 课表网格）
 */
@Component
export struct ClassmateCoursePage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.AUTH_LOGGED_IN) isLoggedIn: boolean = false;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;

  @State keyword: string = '';
  @State isSearching: boolean = false;
  @State hasSearched: boolean = false;
  @State searchResults: StudentItem[] = [];
  @State searchHistory: string[] = [];

  // 当前正在查看课表的同学
  @State viewingName: string = '';
  @State viewingStuNum: string = '';
  @State viewingLessons: StuLesson[] = [];
  @State viewingSelectedWeek: number = 0;
  @State viewingNowWeek: number = 1;
  @State gridRowHeight: number = 52;
  @State isLoadingCourse: boolean = false;
  @State courseError: string = '';

  @State showDetailSheet: boolean = false;
  @State detailLessons: StuLesson[] = [];

  private swiperController: SwiperController = new SwiperController();
  private weekBarScroller: Scroller = new Scroller();

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  private showToast(message: string): void {
    try {
      this.getUIContext().getPromptAction().showToast({ message: message });
    } catch (_err) {
      // 忽略提示框异常
    }
  }

  private scrollWeekBarTo(week: number): void {
    const targetX: number = Math.max(0, (week - 1) * 72);
    this.weekBarScroller.scrollTo({ xOffset: targetX, yOffset: 0, animation: true });
  }

  private selectWeek(week: number, animateSwiper: boolean = true): void {
    const safeWeek: number = Math.max(0, Math.min(20, week));
    this.viewingSelectedWeek = safeWeek;
    this.swiperController.changeIndex(safeWeek, animateSwiper);
    this.scrollWeekBarTo(safeWeek);
  }

  aboutToAppear(): void {
    this.searchHistory = ClassmateRepository.getInstance().getSearchHistory();
    const guessedWeek: number = new SchoolCalendar().getWeekOfTerm();
    if (guessedWeek >= 1 && guessedWeek <= 20) {
      this.viewingNowWeek = guessedWeek;
      this.viewingSelectedWeek = guessedWeek;
    }
  }

  private async handleSearch(): Promise<void> {
    const trimmed: string = this.keyword.trim();
    if (trimmed.length === 0) {
      this.showToast('请输入同学姓名或学号');
      return;
    }
    this.searchHistory = ClassmateRepository.getInstance().addSearchHistory(trimmed);
    this.isSearching = true;
    this.hasSearched = true;
    try {
      this.searchResults = await ClassmateRepository.getInstance().searchPeople(trimmed);
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '搜索失败';
      this.showToast(msg);
      this.searchResults = [];
    } finally {
      this.isSearching = false;
    }
  }

  private async openClassmateCourse(name: string, stuNum: string): Promise<void> {
    this.viewingName = name;
    this.viewingStuNum = stuNum;
    this.viewingLessons = [];
    this.courseError = '';

    const cached: StuLessonBean | null = CourseRepository.getInstance().getCachedCourses(stuNum);
    if (cached !== null) {
      this.viewingLessons = cached.data;
      if (cached.nowWeek >= 1 && cached.nowWeek <= 20) {
        this.viewingNowWeek = cached.nowWeek;
        this.viewingSelectedWeek = cached.nowWeek;
      }
    }

    this.isLoadingCourse = cached === null;
    try {
      const bean: StuLessonBean = await CourseRepository.getInstance().fetchCourses(stuNum, false);
      this.viewingLessons = bean.data;
      if (bean.nowWeek >= 1 && bean.nowWeek <= 20) {
        this.viewingNowWeek = bean.nowWeek;
        this.viewingSelectedWeek = bean.nowWeek;
      }
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '加载课表失败';
      this.courseError = msg;
      if (this.viewingLessons.length > 0) {
        this.showToast(`${msg}（已显示缓存）`);
      }
    } finally {
      this.isLoadingCourse = false;
    }
  }

  @Builder
  private ViewingTopActions(): void {
    M3TonalButton({
      label: '切换同学',
      onPressed: () => {
        this.viewingStuNum = '';
        this.viewingName = '';
      }
    })
  }

  @Builder
  private CourseDetailSheet(): void {
    Column({ space: 12 }) {
      Text(this.detailLessons.length > 1 ? `课程详情（共 ${this.detailLessons.length} 门）` : '课程详情')
        .fontSize(18)
        .fontWeight(FontWeight.Bold)
        .fontColor(this.colors().onSurface)
        .width('100%')
        .padding({ left: 20, right: 20, top: 18 })

      Scroll() {
        Column({ space: 12 }) {
          ForEach(this.detailLessons, (lesson: StuLesson, idx: number) => {
            M3Card({ variant: M3CardVariant.FILLED, cardPadding: 16 }) {
              Column({ space: 6 }) {
                Text(lesson.course)
                  .fontSize(16)
                  .fontWeight(FontWeight.Bold)
                  .fontColor(this.colors().onSurface)
                Text(`时间：周${CourseHelper.WEEKDAY_LABELS[lesson.hash_day]} · ${CourseHelper.getTimeRangeLabel(lesson.begin_lesson, lesson.period)}`)
                  .fontSize(13)
                  .fontColor(this.colors().onSurfaceVariant)
                Text(`教室：${lesson.classroom.length > 0 ? lesson.classroom : '待定'}`)
                  .fontSize(13)
                  .fontColor(this.colors().onSurfaceVariant)
                Text(`教师：${lesson.teacher.length > 0 ? lesson.teacher : '未知'}`)
                  .fontSize(13)
                  .fontColor(this.colors().onSurfaceVariant)
                Text(`周次：${lesson.rawWeek}`)
                  .fontSize(13)
                  .fontColor(this.colors().onSurfaceVariant)
              }
              .width('100%')
              .alignItems(HorizontalAlign.Start)
            }
          }, (lesson: StuLesson, idx: number) => `cm_${lesson.course_num}_${idx}`)
        }
        .padding({ left: 16, right: 16, bottom: 28 })
      }
      .align(Alignment.TopStart)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .backgroundColor(this.colors().surface)
  }

  @Builder
  private SearchView(): void {
    Scroll() {
      Column({ space: 14 }) {
        // Material Design 3 胶囊搜索栏
        Row() {
          Text('⌕')
            .fontSize(18)
            .fontColor(this.colors().onSurfaceVariant)

          TextInput({ placeholder: '搜索同学姓名或学号', text: this.keyword })
            .layoutWeight(1)
            .height(44)
            .backgroundColor(Color.Transparent)
            .fontColor(this.colors().onSurface)
            .placeholderColor(this.colors().outline)
            .padding({ left: 8, right: 8 })
            .onChange((val: string) => {
              this.keyword = val;
            })
            .onSubmit(() => {
              this.handleSearch();
            })

          if (this.keyword.length > 0) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              Text('×')
                .fontSize(18)
                .fontColor(this.colors().onSurfaceVariant)
            }
            .width(32)
            .height(32)
            .backgroundColor(Color.Transparent)
            .margin({ right: 4 })
            .onClick(() => {
              this.keyword = '';
              this.searchResults = [];
              this.hasSearched = false;
            })
          }

          Button({ type: ButtonType.Capsule, stateEffect: true }) {
            if (this.isSearching) {
              LoadingProgress()
                .width(18)
                .height(18)
                .color(this.colors().onPrimary)
            } else {
              Text('搜索')
                .fontSize(14)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.colors().onPrimary)
            }
          }
          .height(40)
          .padding({ left: 18, right: 18 })
          .borderRadius(M3Shapes.full)
          .backgroundColor(this.colors().primary)
          .enabled(!this.isSearching)
          .onClick(() => {
            this.handleSearch();
          })
        }
        .width('100%')
        .height(52)
        .padding({ left: 16, right: 6 })
        .borderRadius(M3Shapes.full)
        .backgroundColor(this.colors().surfaceContainerHigh)
        .alignItems(VerticalAlign.Center)

        // 搜索历史（仅搜索框为空时显示，左对齐单行横向滚动）
        if (this.keyword.trim().length === 0 && this.searchHistory.length > 0) {
          Row({ space: 8 }) {
            Text('最近')
              .fontSize(12)
              .fontColor(this.colors().onSurfaceVariant)

            Scroll() {
              Row({ space: 8 }) {
                ForEach(this.searchHistory, (item: string) => {
                  Row() {
                    Text(item)
                      .fontSize(12.5)
                      .fontColor(this.colors().onSurfaceVariant)
                      .maxLines(1)
                  }
                  .height(30)
                  .padding({ left: 12, right: 12 })
                  .borderRadius(M3Shapes.full)
                  .backgroundColor(this.colors().surfaceContainerHigh)
                  .alignItems(VerticalAlign.Center)
                  .onClick(() => {
                    this.keyword = item;
                    this.handleSearch();
                  })
                }, (item: string) => `hist_${item}`)
              }
            }
            .scrollable(ScrollDirection.Horizontal)
            .align(Alignment.Start)
            .scrollBar(BarState.Off)
            .layoutWeight(1)

            Text('清空')
              .fontSize(12)
              .fontColor(this.colors().onSurfaceVariant)
              .padding({ left: 4, top: 4, bottom: 4 })
              .onClick(() => {
                ClassmateRepository.getInstance().clearSearchHistory();
                this.searchHistory = [];
              })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }

        // 搜索状态与结果列表
        if (this.isSearching) {
          M3LoadingView()
        } else if (!this.hasSearched) {
          M3EmptyState({
            iconText: '◎',
            title: '查询同学课表',
            description: '输入姓名或学号搜索，点击卡片即可查看课表'
          })
        } else if (this.searchResults.length === 0) {
          M3EmptyState({
            iconText: '○',
            title: '未找到匹配同学',
            description: '请确认姓名或学号是否输入正确'
          })
        } else {
          Text(`共找到 ${this.searchResults.length} 位同学`)
            .fontSize(12)
            .fontWeight(FontWeight.Medium)
            .fontColor(this.colors().onSurfaceVariant)
            .width('100%')
            .padding({ left: 4, top: 2 })

          ForEach(this.searchResults, (stu: StudentItem) => {
            M3Card({
              variant: M3CardVariant.ELEVATED,
              cardPadding: 14,
              onCardClick: () => {
                this.openClassmateCourse(stu.name, stu.stuNum);
              }
            }) {
              Row({ space: 12 }) {
                Column({ space: 4 }) {
                  Row({ space: 8 }) {
                    Text(stu.name)
                      .fontSize(16)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().onSurface)
                    Text(stu.stuNum)
                      .fontSize(13)
                      .fontColor(this.colors().primary)
                    if (stu.grade.length > 0) {
                      Text(`${stu.grade}级`)
                        .fontSize(11)
                        .fontWeight(FontWeight.Medium)
                        .fontColor(this.colors().onSecondaryContainer)
                        .backgroundColor(this.colors().secondaryContainer)
                        .borderRadius(M3Shapes.full)
                        .padding({ left: 8, right: 8, top: 2, bottom: 2 })
                    }
                  }
                  .width('100%')
                  .alignItems(VerticalAlign.Center)

                  if (stu.depart.length > 0) {
                    Text(stu.depart)
                      .fontSize(12.5)
                      .fontColor(this.colors().onSurfaceVariant)
                      .width('100%')
                  }

                  if (stu.major.length > 0 || stu.classNum.length > 0) {
                    Text(`${stu.major} ${stu.classNum}`.trim())
                      .fontSize(12.5)
                      .fontColor(this.colors().onSurfaceVariant)
                      .width('100%')
                  }
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                Text('›')
                  .fontSize(20)
                  .fontColor(this.colors().outline)
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }
          }, (stu: StudentItem) => stu.stuNum)
        }

        Blank().height(this.navBarHeight + 16)
      }
      .width('100%')
      .padding({ left: 16, right: 16, top: 8 })
    }
    .width('100%')
    .align(Alignment.TopStart)
    .layoutWeight(1)
  }

  @Builder
  private ViewingScheduleView(): void {
    Column() {
      // 周次切换
      Scroll(this.weekBarScroller) {
        Row({ space: 8 }) {
          ForEach(WEEK_OPTIONS, (week: number) => {
            M3FilterChip({
              label: week === 0 ? '整学期' : (week === this.viewingNowWeek ? `第${week}周(本周)` : `第${week}周`),
              selected: this.viewingSelectedWeek === week,
              onToggle: () => {
                this.selectWeek(week);
              }
            })
          }, (week: number) => `cm_wk_${week}_${this.viewingNowWeek}`)
        }
        .padding({ left: 16, right: 16, top: 6, bottom: 8 })
      }
      .scrollable(ScrollDirection.Horizontal)
      .align(Alignment.Start)
      .scrollBar(BarState.Off)
      .width('100%')
      .backgroundColor(this.colors().surface)

      if (this.isLoadingCourse) {
        Column() {
          M3LoadingView()
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Start)
      } else if (this.courseError.length > 0 && this.viewingLessons.length === 0) {
        Column() {
          M3EmptyState({
            iconText: '!',
            title: '加载失败',
            description: this.courseError,
            actionLabel: '重试',
            onAction: () => {
              this.openClassmateCourse(this.viewingName, this.viewingStuNum);
            }
          })
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Start)
      } else {
        Swiper(this.swiperController) {
          ForEach(WEEK_OPTIONS, (week: number) => {
            Scroll() {
              Column() {
                CourseGridView({
                  lessons: this.viewingLessons,
                  selectedWeek: week,
                  nowWeek: this.viewingNowWeek,
                  rowHeight: this.gridRowHeight,
                  onSelectLessons: (clicked: StuLesson[]) => {
                    this.detailLessons = clicked;
                    this.showDetailSheet = true;
                  }
                })
                Blank().height(this.navBarHeight + 16)
              }
            }
            .align(Alignment.TopStart)
            .width('100%')
            .height('100%')
            .scrollBar(BarState.Off)
          }, (week: number) => `cm_course_page_${week}`)
        }
        .index(this.viewingSelectedWeek)
        .indicator(false)
        .loop(false)
        .cachedCount(1)
        .width('100%')
        .layoutWeight(1)
        .onAreaChange((_oldVal: Area, newVal: Area) => {
          const h: number = Number(newVal.height);
          if (!isNaN(h) && h > 200) {
            const computed: number = Math.max(44, Math.floor((h - 46 - this.navBarHeight) / 12));
            if (Math.abs(computed - this.gridRowHeight) >= 1) {
              this.gridRowHeight = computed;
            }
          }
        })
        .onAnimationStart((_index: number, targetIndex: number) => {
          if (this.viewingSelectedWeek !== targetIndex) {
            this.viewingSelectedWeek = targetIndex;
            this.scrollWeekBarTo(targetIndex);
          }
        })
        .onChange((index: number) => {
          if (this.viewingSelectedWeek !== index) {
            this.viewingSelectedWeek = index;
            this.scrollWeekBarTo(index);
          }
        })
      }
    }
    .layoutWeight(1)
  }

  build() {
    NavDestination() {
      Column() {
        M3TopAppBar({
          title: this.viewingStuNum.length > 0 ? `${this.viewingName}的课表` : '同学课表',
          showBack: true,
          onBack: () => {
            if (this.viewingStuNum.length > 0) {
              this.viewingStuNum = '';
              this.viewingName = '';
            } else {
              this.pageStack.pop();
            }
          },
          trailing: () => {
            if (this.viewingStuNum.length > 0) {
              this.ViewingTopActions();
            }
          }
        })

        if (!this.isLoggedIn) {
          Column() {
            M3EmptyState({
              iconText: '◎',
              title: '登录后使用同学课表',
              description: '查询同学课表需要先登录红岩统一账号。',
              actionLabel: '前往登录',
              onAction: () => {
                this.pageStack.pushPathByName(Routes.LOGIN, null);
              }
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else if (this.viewingStuNum.length > 0) {
          this.ViewingScheduleView()
        } else {
          this.SearchView()
        }
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
      .bindSheet($$this.showDetailSheet, this.CourseDetailSheet(), {
        detents: [SheetSize.MEDIUM, SheetSize.LARGE],
        backgroundColor: this.colors().surface,
        dragBar: true
      })
    }
    .hideTitleBar(true)
  }
}
