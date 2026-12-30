import { AppShell } from '../app/AppShell';
import { AppStorageKeys, ThemeManager } from '../core/theme/M3Theme';

@Entry
@Component
struct Index {
  @StorageProp(AppStorageKeys.IS_DARK) isDark: boolean = false;

  build() {
    Column() {
      AppShell()
    }
    .width('100%')
    .height('100%')
    .backgroundColor(ThemeManager.getColors(this.isDark).background)
  }
}
