import { ApiPaths } from '../../core/config/ApiConfig';
import { ApiException, TokenResponse, UserInfo } from '../../core/network/ApiModels';
import { HttpClient } from '../../core/network/HttpClient';
import { TokenManager } from '../../core/network/TokenManager';
import { Logger } from '../../core/utils/Logger';

const TAG: string = 'AuthRepository';

interface LoginRequestBody {
  stuNum: string;
  idNum: string;
}

/**
 * 登录认证仓库（对接 POST /magipoke/token）
 */
export class AuthRepository {
  private static instance: AuthRepository | null = null;

  static getInstance(): AuthRepository {
    if (AuthRepository.instance === null) {
      AuthRepository.instance = new AuthRepository();
    }
    return AuthRepository.instance;
  }

  async login(stuNum: string, password: string): Promise<void> {
    const trimmedStuNum: string = stuNum.trim();
    const trimmedPassword: string = password.trim();
    const body: LoginRequestBody = {
      stuNum: trimmedStuNum,
      idNum: trimmedPassword
    };

    try {
      const resp: TokenResponse = await HttpClient.getInstance().postJson<TokenResponse>(
        ApiPaths.TOKEN,
        JSON.stringify(body),
        false
      );
      if (resp === undefined || resp.token.length === 0) {
        throw new Error('登录返回数据为空，请稍后重试');
      }
      TokenManager.getInstance().saveLogin(trimmedStuNum, resp.token, resp.refreshToken);
      Logger.info(TAG, `Login succeeded for ${trimmedStuNum}`);
      await this.fetchAndCacheUserInfo();
    } catch (err) {
      if (err instanceof ApiException) {
        throw new Error(AuthRepository.mapLoginError(err.code, err.message));
      }
      if (err instanceof Error) {
        throw err;
      }
      throw new Error('网络异常，请检查网络连接后重试');
    }
  }

  /**
   * 获取当前登录用户真实姓名与资料（失败不阻断登录主流程）
   */
  async fetchAndCacheUserInfo(): Promise<UserInfo | null> {
    if (!TokenManager.getInstance().isLoggedIn()) {
      return null;
    }
    try {
      const info: UserInfo = await HttpClient.getInstance().get<UserInfo>(
        ApiPaths.PERSON_INFO,
        undefined,
        true
      );
      if (info !== undefined && info.stunum !== undefined && info.stunum.length > 0) {
        TokenManager.getInstance().saveUserInfo(info);
        Logger.info(TAG, `Fetched user info for ${info.stunum}`);
        return info;
      }
      return null;
    } catch (err) {
      Logger.warn(TAG, `Failed to fetch user info: ${String(err)}`);
      return null;
    }
  }

  static mapLoginError(code: number, fallback: string): string {
    if (code === 20003) {
      return '用户不存在';
    }
    if (code === 20004) {
      return '学号或密码错误';
    }
    if (code === 20005) {
      return '新生数据还未录入，稍等一下吧～';
    }
    if (code === 40004) {
      return '登录过于频繁，请 15 分钟后再试';
    }
    return fallback.length > 0 ? fallback : `登录失败 (${code})`;
  }
}
