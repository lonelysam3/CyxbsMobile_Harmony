import { M3EmptyState, M3LoadingView } from '../../core/components/M3Components';
import {
  AppStorageKeys,
  M3ColorScheme,
  M3Shapes,
  ThemeManager
} from '../../core/theme/M3Theme';
import { SchoolCalendar } from '../../core/utils/SchoolCalendar';
import {
  BUILDING_OPTIONS,
  BuildingOption,
  BuildingRoomRow,
  EmptyRoomRepository,
  FloorRoomGroup,
  SECTION_OPTIONS,
  SectionOption
} from './EmptyRoomRepository';

const WEEK_LIST: number[] = [
  1, 2, 3, 4, 5, 6, 7, 8, 9, 10,
  11, 12, 13, 14, 15, 16, 17, 18, 19, 20
];

const WEEKDAY_LIST: number[] = [1, 2, 3, 4, 5, 6, 7];
const WEEKDAY_NAMES: string[] = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];

// 统一所有选择框尺寸与间距
const SELECTOR_BOX_WIDTH: number = 66;
const SELECTOR_BOX_HEIGHT: number = 34;
const SELECTOR_GAP: number = 8;

@Component
struct EmptyRoomSelectorBox {
  @Prop label: string = '';
  @Prop selected: boolean = false;
  @Prop usePrimary: boolean = false;
  onTap?: () => void;

  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  build() {
    Column() {
      Text(this.label)
        .fontSize(12.5)
        .fontWeight(this.selected ? FontWeight.Bold : FontWeight.Normal)
        .fontColor(
          this.selected
            ? (this.usePrimary ? this.colors().onPrimary : this.colors().onSecondaryContainer)
            : this.colors().onSurfaceVariant
        )
        .maxLines(1)
    }
    .width(SELECTOR_BOX_WIDTH)
    .height(SELECTOR_BOX_HEIGHT)
    .flexShrink(0)
    .justifyContent(FlexAlign.Center)
    .alignItems(HorizontalAlign.Center)
    .borderRadius(M3Shapes.small)
    .backgroundColor(
      this.selected
        ? (this.usePrimary ? this.colors().primary : this.colors().secondaryContainer)
        : Color.Transparent
    )
    .border({
      width: 1,
      color: this.selected ? Color.Transparent : this.colors().outlineVariant
    })
    .onClick(() => {
      if (this.onTap !== undefined) {
        this.onTap();
      }
    })
  }
}

/**
 * 空教室查询页面（无卡片紧凑布局，统一等宽可横向滑动选择框）
 * - 顶部第 1 行：返回按钮 + 横向周次选择
 * - 顶部第 2 行：星期选择
 * - 中部：按教学楼平铺显示，教学楼名与空教室号同行展示
 * - 底部第 1 行：节次选择（默认不选）
 * - 底部第 2 行：教学楼选择（默认不选）
 */
@Component
export struct EmptyRoomPage {
  @Consume('pageStack') pageStack: NavPathStack;
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;
  @StorageProp(AppStorageKeys.STATUS_BAR_HEIGHT) statusBarHeight: number = 0;
  @StorageProp(AppStorageKeys.NAV_BAR_HEIGHT) navBarHeight: number = 0;

  @State selectedWeek: number = 1;
  @State selectedWeekday: number = 1;
  @State selectedSections: string[] = [];
  @State selectedBuildings: string[] = [];

  @State isLoading: boolean = false;
  @State buildingRows: BuildingRoomRow[] = [];

  private weekScroller: Scroller = new Scroller();
  private requestSeq: number = 0;

  private colors(): M3ColorScheme {
    return ThemeManager.getColors(this.isDark);
  }

  aboutToAppear(): void {
    const calendar: SchoolCalendar = new SchoolCalendar();
    const week: number = calendar.getWeekOfTerm();
    this.selectedWeek = week >= 1 && week <= 20 ? week : 1;
    this.selectedWeekday = SchoolCalendar.getDayOfWeek(new Date());
    // 默认仅选周次和星期，教学楼与节次留空不选
    this.selectedSections = [];
    this.selectedBuildings = [];
  }

  private scrollWeekToSelected(): void {
    const targetX: number = Math.max(0, (this.selectedWeek - 2) * (SELECTOR_BOX_WIDTH + SELECTOR_GAP));
    this.weekScroller.scrollTo({ xOffset: targetX, yOffset: 0, animation: false });
  }

  private selectWeek(week: number): void {
    if (this.selectedWeek === week) {
      return;
    }
    this.selectedWeek = week;
    this.triggerQueryIfReady();
  }

  private selectWeekday(day: number): void {
    if (this.selectedWeekday === day) {
      return;
    }
    this.selectedWeekday = day;
    this.triggerQueryIfReady();
  }

  private toggleSection(code: string): void {
    const idx: number = this.selectedSections.indexOf(code);
    if (idx >= 0) {
      const next: string[] = [];
      for (let i: number = 0; i < this.selectedSections.length; i++) {
        if (this.selectedSections[i] !== code) {
          next.push(this.selectedSections[i]);
        }
      }
      this.selectedSections = next;
    } else {
      const next: string[] = this.selectedSections.slice();
      next.push(code);
      next.sort();
      this.selectedSections = next;
    }
    this.triggerQueryIfReady();
  }

  private toggleBuilding(code: string): void {
    const idx: number = this.selectedBuildings.indexOf(code);
    if (idx >= 0) {
      const next: string[] = [];
      for (let i: number = 0; i < this.selectedBuildings.length; i++) {
        if (this.selectedBuildings[i] !== code) {
          next.push(this.selectedBuildings[i]);
        }
      }
      this.selectedBuildings = next;
    } else {
      const next: string[] = this.selectedBuildings.slice();
      next.push(code);
      next.sort((a: string, b: string) => parseInt(a, 10) - parseInt(b, 10));
      this.selectedBuildings = next;
    }
    this.triggerQueryIfReady();
  }

  private async triggerQueryIfReady(): Promise<void> {
    if (this.selectedBuildings.length === 0 || this.selectedSections.length === 0) {
      this.requestSeq++;
      this.isLoading = false;
      this.buildingRows = [];
      return;
    }

    const seq: number = ++this.requestSeq;
    this.isLoading = true;
    try {
      const rows: BuildingRoomRow[] = await EmptyRoomRepository.getInstance().fetchEmptyRoomsByBuildings(
        this.selectedWeek,
        this.selectedWeekday,
        this.selectedBuildings,
        this.selectedSections
      );
      if (seq !== this.requestSeq) {
        return;
      }
      this.buildingRows = rows;
    } catch (_err) {
      if (seq !== this.requestSeq) {
        return;
      }
      const fallbackRows: BuildingRoomRow[] = [];
      for (let i: number = 0; i < this.selectedBuildings.length; i++) {
        const code: string = this.selectedBuildings[i];
        fallbackRows.push({
          buildCode: code,
          buildLabel: EmptyRoomRepository.getInstance().getBuildingLabel(code),
          rooms: [],
          floorGroups: [],
          failed: false,
          errorMessage: ''
        });
      }
      this.buildingRows = fallbackRows;
    } finally {
      if (seq === this.requestSeq) {
        this.isLoading = false;
      }
    }
  }

  private hasCompleteFilter(): boolean {
    return this.selectedBuildings.length > 0 && this.selectedSections.length > 0;
  }

  build() {
    NavDestination() {
      Column() {
        // 顶部区域：状态栏安全区 + 第1行（返回 + 周次）+ 第2行（星期）
        Column() {
          Blank().height(this.statusBarHeight)

          // 第 1 行：返回按钮与周次选择同行
          Row({ space: 6 }) {
            Button({ type: ButtonType.Circle, stateEffect: true }) {
              Text('←')
                .fontSize(20)
                .fontWeight(FontWeight.Medium)
                .fontColor(this.colors().onSurface)
            }
            .width(40)
            .height(40)
            .flexShrink(0)
            .backgroundColor(Color.Transparent)
            .onClick(() => {
              this.pageStack.pop();
            })

            Scroll(this.weekScroller) {
              Row({ space: SELECTOR_GAP }) {
                ForEach(WEEK_LIST, (w: number) => {
                  EmptyRoomSelectorBox({
                    label: `第${w}周`,
                    selected: this.selectedWeek === w,
                    usePrimary: true,
                    onTap: () => {
                      this.selectWeek(w);
                    }
                  })
                }, (w: number) => `er_wk_${w}`)
              }
              .padding({ right: 12 })
            }
            .scrollable(ScrollDirection.Horizontal)
            .scrollBar(BarState.Off)
            .layoutWeight(1)
            .onAppear(() => {
              this.scrollWeekToSelected();
            })
          }
          .width('100%')
          .height(48)
          .padding({ left: 6, right: 4 })
          .alignItems(VerticalAlign.Center)

          // 第 2 行：星期选择（统一等宽 + 可横向滑动）
          Scroll() {
            Row({ space: SELECTOR_GAP }) {
              ForEach(WEEKDAY_LIST, (d: number) => {
                EmptyRoomSelectorBox({
                  label: WEEKDAY_NAMES[d - 1],
                  selected: this.selectedWeekday === d,
                  usePrimary: false,
                  onTap: () => {
                    this.selectWeekday(d);
                  }
                })
              }, (d: number) => `er_day_${d}`)
            }
            .padding({ left: 12, right: 12 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .align(Alignment.Start)
          .scrollBar(BarState.Off)
          .width('100%')
          .padding({ top: 4, bottom: 10 })
        }
        .width('100%')
        .backgroundColor(this.colors().surface)

        Divider()
          .color(this.colors().outlineVariant)
          .strokeWidth(0.5)

        // 中部结果区域（无卡片，教学楼与空教室号同行平铺）
        if (!this.hasCompleteFilter()) {
          Column() {
            M3EmptyState({
              iconText: '□',
              title: '请选择节次与教学楼',
              description: '在底部勾选要查询的节次和教学楼后自动显示空教室'
            })
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else if (this.isLoading) {
          Column() {
            M3LoadingView()
          }
          .width('100%')
          .layoutWeight(1)
          .justifyContent(FlexAlign.Start)
        } else {
          Scroll() {
            Column() {
              ForEach(this.buildingRows, (row: BuildingRoomRow) => {
                Column() {
                  Row() {
                    Text(row.buildLabel)
                      .fontSize(14)
                      .fontWeight(FontWeight.Bold)
                      .fontColor(this.colors().primary)
                      .width(48)
                      .flexShrink(0)
                      .padding({ top: 3 })

                    if (row.failed || row.rooms.length === 0) {
                      Text('暂无空教室')
                        .fontSize(13)
                        .fontColor(this.colors().outline)
                        .padding({ top: 3 })
                    } else {
                      Column({ space: 6 }) {
                        ForEach(row.floorGroups, (group: FloorRoomGroup) => {
                          Row({ space: 8 }) {
                            Text(group.floorLabel)
                              .fontSize(11.5)
                              .fontWeight(FontWeight.Medium)
                              .fontColor(this.colors().onSecondaryContainer)
                              .backgroundColor(this.colors().secondaryContainer)
                              .borderRadius(M3Shapes.extraSmall)
                              .width(34)
                              .textAlign(TextAlign.Center)
                              .padding({ top: 2, bottom: 2 })
                              .flexShrink(0)

                            Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Start }) {
                              ForEach(group.rooms, (room: string) => {
                                Text(room)
                                  .fontSize(13.5)
                                  .fontColor(this.colors().onSurface)
                                  .margin({ right: 12, bottom: 6 })
                              }, (room: string) => `rm_${row.buildCode}_${group.floorOrder}_${room}`)
                            }
                            .layoutWeight(1)
                          }
                          .width('100%')
                          .alignItems(VerticalAlign.Top)
                        }, (group: FloorRoomGroup) => `fl_${row.buildCode}_${group.floorOrder}_${group.rooms.length}`)
                      }
                      .layoutWeight(1)
                    }
                  }
                  .width('100%')
                  .padding({ left: 14, right: 14, top: 14, bottom: 8 })
                  .alignItems(VerticalAlign.Top)

                  Divider()
                    .color(this.colors().outlineVariant)
                    .strokeWidth(0.5)
                    .margin({ left: 14, right: 14 })
                }
                .width('100%')
              }, (row: BuildingRoomRow) => `brow_${row.buildCode}_${row.rooms.length}_${row.failed ? 1 : 0}`)
            }
            .width('100%')
          }
          .align(Alignment.TopStart)
          .layoutWeight(1)
          .width('100%')
        }

        // 底部固定选择栏：第1行节次，第2行教学楼（统一等宽 + 可横向滑动）
        Divider()
          .color(this.colors().outlineVariant)
          .strokeWidth(0.5)

        Column({ space: SELECTOR_GAP }) {
          // 底部第 1 行：选择节数
          Scroll() {
            Row({ space: SELECTOR_GAP }) {
              ForEach(SECTION_OPTIONS, (s: SectionOption) => {
                EmptyRoomSelectorBox({
                  label: s.label,
                  selected: this.selectedSections.indexOf(s.code) >= 0,
                  usePrimary: false,
                  onTap: () => {
                    this.toggleSection(s.code);
                  }
                })
              }, (s: SectionOption) => `bot_s_${s.code}`)
            }
            .padding({ left: 12, right: 12 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .align(Alignment.Start)
          .scrollBar(BarState.Off)
          .width('100%')

          // 底部第 2 行：选择教学楼
          Scroll() {
            Row({ space: SELECTOR_GAP }) {
              ForEach(BUILDING_OPTIONS, (b: BuildingOption) => {
                EmptyRoomSelectorBox({
                  label: b.label,
                  selected: this.selectedBuildings.indexOf(b.code) >= 0,
                  usePrimary: true,
                  onTap: () => {
                    this.toggleBuilding(b.code);
                  }
                })
              }, (b: BuildingOption) => `bot_b_${b.code}`)
            }
            .padding({ left: 12, right: 12 })
          }
          .scrollable(ScrollDirection.Horizontal)
          .align(Alignment.Start)
          .scrollBar(BarState.Off)
          .width('100%')

          Blank().height(this.navBarHeight)
        }
        .width('100%')
        .padding({ top: 10, bottom: 10 })
        .backgroundColor(this.colors().surfaceContainer)
      }
      .width('100%')
      .height('100%')
      .backgroundColor(this.colors().background)
    }
    .hideTitleBar(true)
  }
}
