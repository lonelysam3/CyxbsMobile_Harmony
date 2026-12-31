import { AbilityConstant, Configuration, ConfigurationConstant, UIAbility, Want } from '@kit.AbilityKit';
import { window } from '@kit.ArkUI';
import { ApiConfig } from '../core/config/ApiConfig';
import { TokenManager } from '../core/network/TokenManager';
import { PreferencesStore } from '../core/storage/PreferencesStore';
import { AppStorageKeys, ThemeManager } from '../core/theme/M3Theme';
import { Logger } from '../core/utils/Logger';
import { AuthRepository } from '../features/auth/AuthRepository';

const TAG: string = 'EntryAbility';

export default class EntryAbility extends UIAbility {
  private mainWindow: window.Window | null = null;

  onCreate(want: Want, launchParam: AbilityConstant.LaunchParam): void {
    Logger.info(TAG, 'Ability onCreate');
    const isDark: boolean = this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    AppStorage.setOrCreate<boolean>(AppStorageKeys.IS_DARK, isDark);
    AppStorage.setOrCreate<number>(AppStorageKeys.STATUS_BAR_HEIGHT, 0);
    AppStorage.setOrCreate<number>(AppStorageKeys.NAV_BAR_HEIGHT, 0);
  }

  async onWindowStageCreate(windowStage: window.WindowStage): Promise<void> {
    Logger.info(TAG, 'Ability onWindowStageCreate');

    await PreferencesStore.getInstance().init(this.context);
    AppStorage.setOrCreate<string>(AppStorageKeys.FILES_DIR, this.context.filesDir);
    const privacyAccepted: boolean =
      PreferencesStore.getInstance().getBoolean(AppStorageKeys.PRIVACY_ACCEPTED, false);
    AppStorage.setOrCreate<boolean>(AppStorageKeys.PRIVACY_ACCEPTED, privacyAccepted);
    const devOptionsEnabled: boolean =
      PreferencesStore.getInstance().getBoolean(AppStorageKeys.DEV_OPTIONS_ENABLED, false);
    AppStorage.setOrCreate<boolean>(AppStorageKeys.DEV_OPTIONS_ENABLED, devOptionsEnabled);
    ApiConfig.init();
    const systemIsDark: boolean =
      this.context.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    ThemeManager.init(systemIsDark);
    TokenManager.getInstance().init();
    if (privacyAccepted && TokenManager.getInstance().isLoggedIn()) {
      AuthRepository.getInstance().fetchAndCacheUserInfo();
    }

    try {
      const win: window.Window = await windowStage.getMainWindow();
      this.mainWindow = win;
      await win.setWindowLayoutFullScreen(true);
      this.updateAvoidAreas(win);
      this.updateSystemBarStyle(win, ThemeManager.isDarkActive());

      win.on('avoidAreaChange', () => {
        this.updateAvoidAreas(win);
      });
    } catch (err) {
      Logger.error(TAG, `Failed to configure immersive window: ${String(err)}`);
    }

    windowStage.loadContent('pages/Index', (err) => {
      if (err.code) {
        Logger.error(TAG, `Failed to load pages/Index: ${JSON.stringify(err)}`);
        return;
      }
      Logger.info(TAG, 'Succeeded in loading pages/Index');
    });
  }

  onConfigurationUpdate(newConfig: Configuration): void {
    const isDark: boolean = newConfig.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK;
    ThemeManager.onSystemColorModeChanged(isDark);
    if (this.mainWindow !== null) {
      this.updateSystemBarStyle(this.mainWindow, ThemeManager.isDarkActive());
    }
  }

  onWindowStageDestroy(): void {
    if (this.mainWindow !== null) {
      try {
        this.mainWindow.off('avoidAreaChange');
      } catch (_err) {
        // Ignore cleanup failure
      }
      this.mainWindow = null;
    }
    Logger.info(TAG, 'Ability onWindowStageDestroy');
  }

  private updateAvoidAreas(win: window.Window): void {
    try {
      const statusArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_SYSTEM);
      const navArea: window.AvoidArea = win.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR);
      const statusVp: number = px2vp(statusArea.topRect.height);
      const navVp: number = px2vp(navArea.bottomRect.height);
      AppStorage.setOrCreate<number>(AppStorageKeys.STATUS_BAR_HEIGHT, statusVp);
      AppStorage.setOrCreate<number>(AppStorageKeys.NAV_BAR_HEIGHT, navVp);
    } catch (err) {
      Logger.warn(TAG, `updateAvoidAreas failed: ${String(err)}`);
    }
  }

  private updateSystemBarStyle(win: window.Window, isDark: boolean): void {
    const props: window.SystemBarProperties = {
      statusBarContentColor: isDark ? '#E1E2E8' : '#191C20',
      navigationBarContentColor: isDark ? '#E1E2E8' : '#191C20',
      statusBarColor: '#00000000',
      navigationBarColor: '#00000000'
    };
    win.setWindowSystemBarProperties(props).catch((err: Error) => {
      Logger.warn(TAG, `setWindowSystemBarProperties failed: ${err.message}`);
    });
  }
}
