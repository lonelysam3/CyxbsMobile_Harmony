import { util } from '@kit.ArkTS';

/**
 * 后端通用状态响应
 */
export interface ApiStatus {
  status: number;
  info: string;
}

/**
 * 后端通用数据包装响应
 */
export interface ApiWrapper<T> {
  status: number;
  info: string;
  data?: T;
  error?: string | Record<string, Object>;
}

/**
 * 登录 / 刷新接口返回的 Token 数据
 */
export interface TokenResponse {
  token: string;
  refreshToken: string;
}

/**
 * 个人信息（对齐 GET /magipoke/person/info）
 */
export interface UserInfo {
  gender: string;
  photo_src: string;
  stunum: string;
  username: string;
  nickname: string;
  college: string;
  introduction?: string;
  phone?: string;
  qq?: string;
  birthday?: string;
}

/**
 * 本地持久化的账户 Token 结构
 */
export interface StoredAccountToken {
  stuNum: string;
  token: string;
  refreshToken: string;
  tokenExpiredAt: number;
  refreshTokenExpiredAt: number;
}

/**
 * API 业务异常
 */
export class ApiException extends Error {
  readonly code: number;
  readonly httpStatus: number;

  constructor(code: number, message: string, httpStatus: number = 200) {
    super(message);
    this.name = 'ApiException';
    this.code = code;
    this.httpStatus = httpStatus;
  }
}

interface JwtPayload {
  exp?: number;
}

/**
 * JWT 辅助解析工具（解析 exp 过期时间戳，单位毫秒）
 */
export class JwtHelper {
  static parseExpMillis(jwt: string): number {
    try {
      const parts: string[] = jwt.split('.');
      if (parts.length < 2) {
        return 0;
      }
      let base64: string = parts[1].replace(/-/g, '+').replace(/_/g, '/');
      const padLen: number = base64.length % 4;
      if (padLen > 0) {
        base64 = base64 + '='.repeat(4 - padLen);
      }
      const helper: util.Base64Helper = new util.Base64Helper();
      const bytes: Uint8Array = helper.decodeSync(base64);
      const decoder: util.TextDecoder = util.TextDecoder.create('utf-8');
      const jsonStr: string = decoder.decodeToString(bytes);
      const payload: JwtPayload = JSON.parse(jsonStr) as JwtPayload;
      if (payload.exp !== undefined && typeof payload.exp === 'number') {
        return payload.exp * 1000;
      }
      return 0;
    } catch (_err) {
      return 0;
    }
  }
}
