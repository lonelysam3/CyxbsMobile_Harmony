import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { Logger } from '../utils/Logger';

const TAG: string = 'PreferencesStore';
const STORE_NAME: string = 'cyxbs_harmony_prefs';

/**
 * 轻量级持久化存储单例（基于 @kit.ArkData preferences）
 */
export class PreferencesStore {
  private static instance: PreferencesStore | null = null;
  private prefs: preferences.Preferences | null = null;

  static getInstance(): PreferencesStore {
    if (PreferencesStore.instance === null) {
      PreferencesStore.instance = new PreferencesStore();
    }
    return PreferencesStore.instance;
  }

  async init(context: common.Context): Promise<void> {
    if (this.prefs !== null) {
      return;
    }
    try {
      const options: preferences.Options = { name: STORE_NAME };
      this.prefs = await preferences.getPreferences(context, options);
      Logger.info(TAG, 'Preferences initialized');
    } catch (err) {
      Logger.error(TAG, `Failed to init preferences: ${String(err)}`);
    }
  }

  getString(key: string, defaultValue: string = ''): string {
    if (this.prefs === null) {
      return defaultValue;
    }
    try {
      const val: preferences.ValueType = this.prefs.getSync(key, defaultValue);
      return typeof val === 'string' ? val : defaultValue;
    } catch (err) {
      Logger.error(TAG, `getString failed (${key}): ${String(err)}`);
      return defaultValue;
    }
  }

  putString(key: string, value: string): void {
    if (this.prefs === null) {
      return;
    }
    try {
      this.prefs.putSync(key, value);
      this.prefs.flush().catch((err: Error) => {
        Logger.error(TAG, `flush failed (${key}): ${err.message}`);
      });
    } catch (err) {
      Logger.error(TAG, `putString failed (${key}): ${String(err)}`);
    }
  }

  getNumber(key: string, defaultValue: number = 0): number {
    if (this.prefs === null) {
      return defaultValue;
    }
    try {
      const val: preferences.ValueType = this.prefs.getSync(key, defaultValue);
      return typeof val === 'number' ? val : defaultValue;
    } catch (err) {
      Logger.error(TAG, `getNumber failed (${key}): ${String(err)}`);
      return defaultValue;
    }
  }

  putNumber(key: string, value: number): void {
    if (this.prefs === null) {
      return;
    }
    try {
      this.prefs.putSync(key, value);
      this.prefs.flush().catch((err: Error) => {
        Logger.error(TAG, `flush failed (${key}): ${err.message}`);
      });
    } catch (err) {
      Logger.error(TAG, `putNumber failed (${key}): ${String(err)}`);
    }
  }

  getBoolean(key: string, defaultValue: boolean = false): boolean {
    if (this.prefs === null) {
      return defaultValue;
    }
    try {
      const val: preferences.ValueType = this.prefs.getSync(key, defaultValue);
      return typeof val === 'boolean' ? val : defaultValue;
    } catch (err) {
      Logger.error(TAG, `getBoolean failed (${key}): ${String(err)}`);
      return defaultValue;
    }
  }

  putBoolean(key: string, value: boolean): void {
    if (this.prefs === null) {
      return;
    }
    try {
      this.prefs.putSync(key, value);
      this.prefs.flush().catch((err: Error) => {
        Logger.error(TAG, `flush failed (${key}): ${err.message}`);
      });
    } catch (err) {
      Logger.error(TAG, `putBoolean failed (${key}): ${String(err)}`);
    }
  }

  remove(key: string): void {
    if (this.prefs === null) {
      return;
    }
    try {
      this.prefs.deleteSync(key);
      this.prefs.flush().catch((err: Error) => {
        Logger.error(TAG, `flush failed on remove (${key}): ${err.message}`);
      });
    } catch (err) {
      Logger.error(TAG, `remove failed (${key}): ${String(err)}`);
    }
  }

  clear(): void {
    if (this.prefs === null) {
      return;
    }
    try {
      this.prefs.clearSync();
      this.prefs.flush().catch((err: Error) => {
        Logger.error(TAG, `flush failed on clear: ${err.message}`);
      });
    } catch (err) {
      Logger.error(TAG, `clear failed: ${String(err)}`);
    }
  }
}
