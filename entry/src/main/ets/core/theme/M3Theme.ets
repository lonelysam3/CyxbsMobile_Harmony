import { PreferencesStore } from '../storage/PreferencesStore';

/**
 * Material Design 3 主题模式
 */
export enum M3ThemeMode {
  SYSTEM = 'system',
  LIGHT = 'light',
  DARK = 'dark'
}

/**
 * 全局 AppStorage 键名常量
 */
export class AppStorageKeys {
  static readonly IS_DARK: string = 'm3_is_dark';
  static readonly THEME_MODE: string = 'm3_theme_mode';
  static readonly STATUS_BAR_HEIGHT: string = 'win_status_bar_height';
  static readonly NAV_BAR_HEIGHT: string = 'win_nav_bar_height';
  static readonly AUTH_LOGGED_IN: string = 'auth_is_logged_in';
  static readonly AUTH_TOURIST: string = 'auth_is_tourist';
  static readonly AUTH_STU_NUM: string = 'auth_stu_num';
  static readonly AUTH_USER_NAME: string = 'auth_user_name';
  static readonly AUTH_USER_AVATAR: string = 'auth_user_avatar';
  static readonly AUTH_USER_VERSION: string = 'auth_user_version';
  static readonly FILES_DIR: string = 'app_files_dir';
  static readonly PRIVACY_ACCEPTED: string = 'privacy_policy_accepted';
  static readonly DEV_OPTIONS_ENABLED: string = 'dev_options_enabled';
}

/**
 * Material Design 3 圆角规范（单位：vp）
 */
export class M3Shapes {
  static readonly extraSmall: number = 4;
  static readonly small: number = 8;
  static readonly medium: number = 12;
  static readonly large: number = 16;
  static readonly extraLarge: number = 24;
  static readonly full: number = 999;
}

/**
 * Material Design 3 字体阶梯（单位：fp）
 */
export class M3Typography {
  static readonly headlineSmall: number = 24;
  static readonly titleLarge: number = 22;
  static readonly titleMedium: number = 16;
  static readonly titleSmall: number = 14;
  static readonly bodyLarge: number = 16;
  static readonly bodyMedium: number = 14;
  static readonly bodySmall: number = 12;
  static readonly labelLarge: number = 14;
  static readonly labelMedium: number = 12;
  static readonly labelSmall: number = 11;
}

/**
 * Material Design 3 海拔阴影（轻柔冷色调投影，暗色模式改用色调层级+微描边）
 */
export class M3Elevation {
  static level1(isDark: boolean): ShadowOptions {
    if (isDark) {
      return { radius: 8, color: '#33000000', offsetX: 0, offsetY: 2 };
    }
    return { radius: 12, color: '#1A1B2E4B', offsetX: 0, offsetY: 3 };
  }

  static level2(isDark: boolean): ShadowOptions {
    if (isDark) {
      return { radius: 12, color: '#44000000', offsetX: 0, offsetY: 4 };
    }
    return { radius: 18, color: '#221B2E4B', offsetX: 0, offsetY: 5 };
  }

  static level3(isDark: boolean): ShadowOptions {
    if (isDark) {
      return { radius: 20, color: '#55000000', offsetX: 0, offsetY: 6 };
    }
    return { radius: 24, color: '#281B2E4B', offsetX: 0, offsetY: 8 };
  }
}

/**
 * Material Design 3 色彩令牌（Seed Color: #2B6CB0 重邮蓝）
 */
export interface M3ColorScheme {
  primary: string;
  onPrimary: string;
  primaryContainer: string;
  onPrimaryContainer: string;

  secondary: string;
  onSecondary: string;
  secondaryContainer: string;
  onSecondaryContainer: string;

  tertiary: string;
  onTertiary: string;
  tertiaryContainer: string;
  onTertiaryContainer: string;

  background: string;
  onBackground: string;

  surface: string;
  onSurface: string;
  surfaceVariant: string;
  onSurfaceVariant: string;

  surfaceContainerLowest: string;
  surfaceContainerLow: string;
  surfaceContainer: string;
  surfaceContainerHigh: string;
  surfaceContainerHighest: string;

  outline: string;
  outlineVariant: string;

  error: string;
  onError: string;
  errorContainer: string;
  onErrorContainer: string;

  // 课表色板（柔和 M3 Tonal Pastel）
  courseColors: string[];
  courseTextColors: string[];
}

export const M3LightColorScheme: M3ColorScheme = {
  primary: '#2B6CB0',
  onPrimary: '#FFFFFF',
  primaryContainer: '#D4E4FF',
  onPrimaryContainer: '#001C3A',

  secondary: '#525F70',
  onSecondary: '#FFFFFF',
  secondaryContainer: '#D6E3F7',
  onSecondaryContainer: '#0F1C2B',

  tertiary: '#6A5778',
  onTertiary: '#FFFFFF',
  tertiaryContainer: '#F2DAFF',
  onTertiaryContainer: '#241432',

  background: '#F3F6FC',
  onBackground: '#181C22',

  surface: '#F3F6FC',
  onSurface: '#181C22',
  surfaceVariant: '#DFE5F0',
  onSurfaceVariant: '#434852',

  surfaceContainerLowest: '#FFFFFF',
  surfaceContainerLow: '#F9FBFF',
  surfaceContainer: '#EAEFF8',
  surfaceContainerHigh: '#E1E8F5',
  surfaceContainerHighest: '#D6E0F0',

  outline: '#727885',
  outlineVariant: '#C7D0DF',

  error: '#BA1A1A',
  onError: '#FFFFFF',
  errorContainer: '#FFDAD6',
  onErrorContainer: '#410002',

  courseColors: [
    '#DBEAFE', '#DCFCE7', '#FEF3C7', '#FCE7F3',
    '#EDE9FE', '#FFEDD5', '#CCFBF1', '#E0E7FF'
  ],
  courseTextColors: [
    '#1E3A8A', '#14532D', '#78350F', '#831843',
    '#4C1D95', '#7C2D12', '#134E4A', '#312E81'
  ]
};

export const M3DarkColorScheme: M3ColorScheme = {
  primary: '#A4C9FF',
  onPrimary: '#00315D',
  primaryContainer: '#004884',
  onPrimaryContainer: '#D4E4FF',

  secondary: '#BAC7DB',
  onSecondary: '#243140',
  secondaryContainer: '#3B4858',
  onSecondaryContainer: '#D6E3F7',

  tertiary: '#D6BEE5',
  onTertiary: '#3A2948',
  tertiaryContainer: '#524060',
  onTertiaryContainer: '#F2DAFF',

  background: '#0F1218',
  onBackground: '#E2E6EE',

  surface: '#0F1218',
  onSurface: '#E2E6EE',
  surfaceVariant: '#404756',
  onSurfaceVariant: '#C2C8D5',

  surfaceContainerLowest: '#141820',
  surfaceContainerLow: '#191E28',
  surfaceContainer: '#1F2531',
  surfaceContainerHigh: '#262D3B',
  surfaceContainerHighest: '#303848',

  outline: '#8B93A3',
  outlineVariant: '#3D4556',

  error: '#FFB4AB',
  onError: '#690005',
  errorContainer: '#93000A',
  onErrorContainer: '#FFDAD6',

  courseColors: [
    '#1E3A5F', '#1A3D2E', '#4A3718', '#4E2038',
    '#342454', '#4C2B18', '#153F3D', '#252C5A'
  ],
  courseTextColors: [
    '#BFDBFE', '#BBF7D0', '#FDE68A', '#FBCFE8',
    '#DDD6FE', '#FED7AA', '#99F6E4', '#C7D2FE'
  ]
};

/**
 * 主题管理器（支持跟随系统 / 浅色 / 深色三态切换）
 */
export class ThemeManager {
  private static readonly KEY_THEME_MODE: string = 'm3_theme_mode';
  private static systemIsDark: boolean = false;
  private static currentMode: M3ThemeMode = M3ThemeMode.SYSTEM;

  static init(systemIsDark: boolean): void {
    ThemeManager.systemIsDark = systemIsDark;
    const saved: string = PreferencesStore.getInstance().getString(
      ThemeManager.KEY_THEME_MODE,
      M3ThemeMode.SYSTEM
    );
    if (saved === M3ThemeMode.LIGHT) {
      ThemeManager.currentMode = M3ThemeMode.LIGHT;
    } else if (saved === M3ThemeMode.DARK) {
      ThemeManager.currentMode = M3ThemeMode.DARK;
    } else {
      ThemeManager.currentMode = M3ThemeMode.SYSTEM;
    }
    ThemeManager.apply();
  }

  static setThemeMode(mode: M3ThemeMode): void {
    ThemeManager.currentMode = mode;
    PreferencesStore.getInstance().putString(ThemeManager.KEY_THEME_MODE, mode);
    ThemeManager.apply();
  }

  static onSystemColorModeChanged(isDark: boolean): void {
    ThemeManager.systemIsDark = isDark;
    if (ThemeManager.currentMode === M3ThemeMode.SYSTEM) {
      ThemeManager.apply();
    }
  }

  static getThemeMode(): M3ThemeMode {
    return ThemeManager.currentMode;
  }

  static isDarkActive(): boolean {
    if (ThemeManager.currentMode === M3ThemeMode.DARK) {
      return true;
    }
    if (ThemeManager.currentMode === M3ThemeMode.LIGHT) {
      return false;
    }
    return ThemeManager.systemIsDark;
  }

  static getColors(isDark: boolean): M3ColorScheme {
    return isDark ? M3DarkColorScheme : M3LightColorScheme;
  }

  private static apply(): void {
    const isDark: boolean = ThemeManager.isDarkActive();
    AppStorage.setOrCreate<string>(AppStorageKeys.THEME_MODE, ThemeManager.currentMode);
    AppStorage.setOrCreate<boolean>(AppStorageKeys.IS_DARK, isDark);
  }
}
