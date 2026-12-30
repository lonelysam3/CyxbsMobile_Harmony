import { hilog } from '@kit.PerformanceAnalysisKit';

const LOG_DOMAIN: number = 0x4359;
const LOG_TAG: string = 'CyxbsHarmony';

/**
 * 统一日志工具（基于 hilog）
 */
export class Logger {
  static debug(tag: string, message: string): void {
    hilog.debug(LOG_DOMAIN, LOG_TAG, '[%{public}s] %{public}s', tag, message);
  }

  static info(tag: string, message: string): void {
    hilog.info(LOG_DOMAIN, LOG_TAG, '[%{public}s] %{public}s', tag, message);
  }

  static warn(tag: string, message: string): void {
    hilog.warn(LOG_DOMAIN, LOG_TAG, '[%{public}s] %{public}s', tag, message);
  }

  static error(tag: string, message: string): void {
    hilog.error(LOG_DOMAIN, LOG_TAG, '[%{public}s] %{public}s', tag, message);
  }
}
