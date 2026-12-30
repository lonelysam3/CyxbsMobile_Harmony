import { promptAction } from '@kit.ArkUI';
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
import { CourseGridView } from '../course/CourseGridView';
import { CourseHelper, StuLesson, StuLessonBean } from '../course/CourseModels';
import { CourseRepository } from '../course/CourseRepository';
import { LinkStuBean, StudentItem } from './ClassmateModels';
import { ClassmateRepository } from './ClassmateRepository';

const WEEK_OPTIONS: number[] = [
  0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
  11, 12, 13, 14, 15, 16, 17, 18, 19, 20
];

/**
 * 同学课表页面（搜人、关联课表管理、复用 M3 课表网格查看）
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
  @State linkedStudent: LinkStuBean | null = null;
  @State isLoadingLink: boolean = false;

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
    const guessedWeek: number = new SchoolCalendar().getWeekOfTerm();
    if (guessedWeek >= 1 && guessedWeek <= 20) {
      this.viewingNowWeek = guessedWeek;
      this.viewingSelectedWeek = guessedWeek;
    }
    if (this.isLoggedIn) {
      this.loadLinkedStudent();
    }
  }

  private async loadLinkedStudent(): Promise<void> {
    this.isLoadingLink = true;
    try {
      this.linkedStudent = await ClassmateRepository.getInstance().getLinkStudent();
    } catch (_err) {
      this.linkedStudent = null;
    } finally {
      this.isLoadingLink = false;
    }
  }

  private async handleSearch(): Promise<void> {
    const trimmed: string = this.keyword.trim();
    if (trimmed.length === 0) {
      promptAction.showToast({ message: '请输入同学姓名或学号' });
      return;
    }
    this.isSearching = true;
    this.hasSearched = true;
    try {
      this.searchResults = await ClassmateRepository.getInstance().searchPeople(trimmed);
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '搜索失败';
      promptAction.showToast({ message: msg });
      this.searchResults = [];
    } finally {
      this.isSearching = false;
    }
  }

  private async handleSetLink(stu: StudentItem): Promise<void> {
    try {
      this.linkedStudent = await ClassmateRepository.getInstance().changeLinkStudent(stu.stuNum);
      promptAction.showToast({ message: `已关联 ${stu.name}` });
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '关联失败';
      promptAction.showToast({ message: msg });
    }
  }

  private async handleRemoveLink(): Promise<void> {
    try {
      await ClassmateRepository.getInstance().deleteLinkStudent();
      this.linkedStudent = null;
      promptAction.showToast({ message: '已取消关联' });
    } catch (err) {
      const msg: string = err instanceof Error ? err.message : '取消关联失败';
      promptAction.showToast({ message: msg });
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
        promptAction.showToast({ message: `${msg}（已显示缓存）` });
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
  private SearchAndLinkView(): void {
    Scroll() {
      Column({ space: 14 }) {
        // 已关联同学卡片
        if (this.isLoadingLink) {
          M3Card({ variant: M3CardVariant.FILLED }) {
            Row({ space: 10 }) {
              LoadingProgress().width(20).height(20).color(this.colors().primary)
              Text('正在获取关联同学...')
                .fontSize(13)
                .fontColor(this.colors().onSurfaceVariant)
            }
          }
        } else if (this.linkedStudent !== null) {
          M3Card({ variant: M3CardVariant.FILLED }) {
            Column({ space: 10 }) {
              Row() {
                Text('已关联同学')
                  .fontSize(12)
                  .fontWeight(FontWeight.Medium)
                  .fontColor(this.colors().onPrimaryContainer)
                  .backgroundColor(this.colors().primaryContainer)
                  .borderRadius(M3Shapes.full)
                  .padding({ left: 8, right: 8, top: 3, bottom: 3 })
                Blank()
                Text('取消关联')
                  .fontSize(12)
                  .fontColor(this.colors().error)
                  .onClick(() => {
                    this.handleRemoveLink();
                  })
              }
              .width('100%')

              Row() {
                Column({ space: 2 }) {
                  Text(this.linkedStudent.name)
                    .fontSize(17)
                    .fontWeight(FontWeight.Bold)
                    .fontColor(this.colors().onSurface)
                  Text(`${this.linkedStudent.stuNum}${this.linkedStudent.major.length > 0 ? ' · ' + this.linkedStudent.major : ''}`)
                    .fontSize(12)
                    .fontColor(this.colors().onSurfaceVariant)
                }
                .alignItems(HorizontalAlign.Start)
                .layoutWeight(1)

                M3TonalButton({
                  label: '查看课表',
                  onPressed: () => {
                    if (this.linkedStudent !== null) {
                      this.openClassmateCourse(this.linkedStudent.name, this.linkedStudent.stuNum);
                    }
                  }
                })
              }
              .width('100%')
              .alignItems(VerticalAlign.Center)
            }
          }
        }

        // 搜索栏
        M3Card({ variant: M3CardVariant.OUTLINED, cardPadding: 12 }) {
          Row({ space: 8 }) {
            TextInput({ placeholder: '输入姓名或学号搜索同学', text: this.keyword })
              .layoutWeight(1)
              .height(42)
              .backgroundColor(Color.Transparent)
              .fontColor(this.colors().onSurface)
              .placeholderColor(this.colors().outline)
              .onChange((val: string) => {
                this.keyword = val;
              })
              .onSubmit(() => {
                this.handleSearch();
              })

            M3FilledButton({
              label: '搜索',
              buttonWidth: '72',
              isLoading: this.isSearching,
              onPressed: () => {
                this.handleSearch();
              }
            })
          }
          .width('100%')
          .alignItems(VerticalAlign.Center)
        }

        // 搜索结果列表
        if (this.isSearching) {
          M3LoadingView({ message: '正在搜索同学...' })
        } else if (this.hasSearched && this.searchResults.length === 0) {
          M3EmptyState({
            iconText: '○',
            title: '未找到匹配同学',
            description: '请确认姓名或学号是否输入正确'
          })
        } else {
          ForEach(this.searchResults, (stu: StudentItem) => {
            M3Card({ variant: M3CardVariant.ELEVATED, cardPadding: 14 }) {
              Column({ space: 8 }) {
                Row() {
                  Column({ space: 3 }) {
                    Text(stu.name)
                      .fontSize(16)
                      .fontWeight(FontWeight.Medium)
                      .fontColor(this.colors().onSurface)
                    Text(stu.stuNum)
                      .fontSize(12)
                      .fontColor(this.colors().primary)
                  }
                  .alignItems(HorizontalAlign.Start)
                  .layoutWeight(1)

                  if (stu.grade.length > 0) {
                    Text(`${stu.grade}级`)
                      .fontSize(11)
                      .fontColor(this.colors().onSurfaceVariant)
                  }
                }
                .width('100%')

                if (stu.depart.length > 0 || stu.major.length > 0) {
                  Text(`${stu.depart} ${stu.major} ${stu.classNum}`.trim())
                    .fontSize(12)
                    .fontColor(this.colors().onSurfaceVariant)
                    .width('100%')
                }

                Row({ space: 8 }) {
                  M3TonalButton({
                    label: '查看课表',
                    onPressed: () => {
                      this.openClassmateCourse(stu.name, stu.stuNum);
                    }
                  })
                  M3FilterChip({
                    label: this.linkedStudent !== null && this.linkedStudent.stuNum === stu.stuNum
                      ? '已关联'
                      : '设为关联',
                    selected: this.linkedStudent !== null && this.linkedStudent.stuNum === stu.stuNum,
                    onToggle: () => {
                      this.handleSetLink(stu);
                    }
                  })
                }
                .width('100%')
                .margin({ top: 2 })
              }
            }
          }, (stu: StudentItem) => stu.stuNum)
        }

        Blank().height(this.navBarHeight + 16)
      }
      .padding({ left: 16, right: 16, top: 8 })
    }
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
              label: week === 0 ? '整学期' : (week === this.viewingNowWeek ? `第${week}周*` : `第${week}周`),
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
      .scrollBar(BarState.Off)
      .width('100%')
      .backgroundColor(this.colors().surface)

      if (this.isLoadingCourse) {
        Column() {
          M3LoadingView({ message: `正在加载 ${this.viewingName} 的课表...` })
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
          subtitle: this.viewingStuNum.length > 0 ? this.viewingStuNum : '搜索同学或管理关联课表',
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
              description: '查询同学课表和管理关联课表需要先登录红岩统一账号。',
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
          this.SearchAndLinkView()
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
